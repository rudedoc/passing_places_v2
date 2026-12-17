# Step 8 of 9. Finds the landmark a story's book names inside the place its pin stands for:
# a castle, abbey, church, churchyard, bridge, well, cross, round tower or town gate. Only
# the book's own words for where count (its place name and the words around it), and only
# where they are found in the book: the type the model gave is not evidence.
#
# Candidates of the kind named are the SMR's records (monuments) and OpenStreetMap's
# features (osm_features) within the pin's circle, and for a townland the SMR's records in
# that townland. A modern church counts only where no old one is found. Records within 150 m
# of each other are one site, mapped twice. A site is found when the book's words name it,
# every word of its name ("his own Castle of Trim" names Trim Castle; Dunsoughly and
# Dunsoghly are one word), or when it is the only site of that kind there. Several sites,
# or none, leave the story at its pin. The point is an SMR record's where the site has one
# (CC BY 4.0), else OpenStreetMap's (ODbL). A pin already at a site, or wider than a
# parish, is not looked in.
class FindLandmark
  VERSION = "landmark-v2"
  LOOKED = %w[street townland settlement city feature parish].freeze
  SITE = 150 # metres

  # Each kind: the book's words for it, the SMR's classes, and OpenStreetMap's kinds and names.
  KINDS = {
    "churchyard" => [ /\b(church-?yards?|graveyards?|cemeter(y|ies)|burial[- ]grounds?)\b/i, [ "Graveyard", "Burial ground", "Churchyard" ],
                      /\A(burial|historic:(grave_yard|cemetery))\z/, /\b(graveyard|cemetery|churchyard)\b/i ],
    "abbey" => [ /\b(abbeys?|monaster(y|ies)|priory|friary|convent|nunnery)\b/i, [ "Religious house%" ],
                 /\A(monastery|historic:(monastery|abbey|priory))\z/, /\b(abbey|priory|friary|monastery)\b/i ],
    "church" => [ /\b(church(es)?|chapels?|cathedral)\b/i, [ "Church", "Cathedral", "Ecclesiastical site", "Ecclesiastical enclosure" ],
                  /\A(worship|church|historic:(church|chapel|cathedral))\z/, /\b(church|chapel|cathedral)\b/i ],
    "castle" => [ /\b(castles?|strongholds?|fortress)\b/i, [ "Castle%" ], /\A(castle|historic:(castle|tower_house))\z/, /\bcastle\b/i ],
    "bridge" => [ /\bbridges?\b/i, [ "Bridge" ], /\A(bridge|man_made:bridge|historic:bridge)\z/, /\bbridge\b/i ],
    "well" => [ /\b(holy wells?|[[:alpha:]]+'s well|well of)\b/i, [ "Ritual site - holy well", "Well" ],
                /\A(historic:(holy_well|well)|man_made:water_well|spring)\z/, /\bwell\b/i ],
    "cross" => [ /\b(the|a|high|market|wayside|stone|old|[[:alpha:]]+'s) cross(es)?\b(?![- ]?(roads?|streets?|ways?))/i, [ "Cross", "Cross - %" ], /\A(historic:\w*cross|man_made:cross)\z/, /\bcross\b/i ],
    "round tower" => [ /\bround tower\b/i, [ "Round tower" ], /\Ahistoric:round_tower\z/, /\bround tower\b/i ],
    "gate" => [ /\b(town|city)? ?gate\b/i, [ "Gateway", "Gatehouse", "Town defences" ], /\A(gate|historic:city_gate)\z/, /\bgate\b/i ]
  }.freeze
  CHURCHES = %w[churchyard abbey church].freeze # one family: a name of one does not rule out another
  # Words of a landmark's name that say what it is, not which: a name of these alone names nothing.
  GENERIC = %w[the of at in a an and saint st s old county city castle keep abbey church churchyard graveyard cemetery
               bridge well holy cross high round tower gate priory friary monastery cathedral chapel ruins ruin].freeze

  def self.call(pin) = new(pin).call

  def initialize(pin)
    @pin = pin
    @place = pin.choice.place
    @story = pin.choice.lookup.story
  end

  def call
    Landmark.where(pin: @pin).delete_all
    Landmark.create!(pin: @pin, landmark_version: VERSION, **decide)
  end

  private

  def decide
    return { outcome: "skipped", reason: "No point to look around." } unless @pin.pinned?
    return { outcome: "skipped", reason: "Pinned as a #{@pin.precision}: #{@pin.precision == 'site' ? 'nothing finer to find' : 'too wide to pick a landmark in'}." } unless LOOKED.include?(@pin.precision)

    words = [ (@story.place_name if @story.place_name_found), (@story.place_words if @story.place_words_found) ].compact.join(" ")
    return { outcome: "unnamed", reason: "None of the words for where were found in the book." } if words.blank?

    kind, (_, classes, osm_kinds, osm_names) = KINDS.find { |_, (pattern)| words.match?(pattern) }
    return { outcome: "unnamed", words:, reason: "The book's words for where (“#{words}”) name no landmark." } unless kind

    candidates = old_first(smr(classes) + osm(kind, osm_kinds, osm_names))
    named = candidates.select { |candidate| named?(candidate["name"], words) }
    pool, rule = named.any? ? [ named, "named" ] : [ candidates, "only_one" ]
    sites = sites_of(pool)
    base = { kind:, words:, considered: candidates.map { |candidate| candidate.merge("named" => named.include?(candidate)) } }
    area = "#{@pin.radius} m of #{@place.name}'s point#{' or in its townland' if @pin.precision == 'townland'}"
    return base.merge(outcome: "none", reason: "The book's words name #{kind.start_with?(/[aeiou]/) ? "an" : "a"} #{kind} (“#{words}”), but none is recorded within #{area}.") if sites.empty?
    return base.merge(outcome: "several", reason: several(kind, sites, rule, area)) if sites.many?

    base.merge(found(sites.first, candidates, rule, kind, area))
  end

  # The SMR's records of the kind: in the pin's circle, and for a townland, recorded in it.
  def smr(classes)
    records = Monument.located.where(source: "smr").where(classes.map { "kind LIKE ?" }.join(" OR "), *classes).where.not("kind LIKE '%present location%'")
    found = records.near(@pin.latitude, @pin.longitude, @pin.radius).to_a
    found |= records.where(townland: @place.name.upcase, county: @place.county.to_s.upcase).to_a if @pin.precision == "townland"
    found.map { |record| candidate("smr", record.ref, record.name, record.kind, record, record.url, old: true) }
  end

  # OpenStreetMap's features of the kind, less those whose name says they are another kind
  # (Our Lady's Well, a place of worship, is no church).
  def osm(kind, kinds, names)
    others = KINDS.except(kind, *(CHURCHES if CHURCHES.include?(kind))).values.map(&:last)
    features = OsmFeature.near(@pin.latitude, @pin.longitude, @pin.radius).select do |feature|
      name = feature.name.to_s
      (feature.kind.match?(kinds) || name.match?(names)) && (name.match?(names) || others.none? { |other| name.match?(other) })
    end
    features.reject { |feature| feature.kind == "worship" && !feature.tags["religion"].in?([ nil, "christian" ]) }.map do |feature|
      old = feature.tags.keys.intersect?(%w[historic ruins heritage]) || !%w[worship church].include?(feature.kind)
      candidate("osm", "#{feature.osm_type}/#{feature.osm_id}", feature.name, feature.kind, feature, feature.url, old:)
    end
  end

  def candidate(source, ref, name, kind, row, url, old:)
    point = { "latitude" => row.latitude.to_f, "longitude" => row.longitude.to_f }
    { "source" => source, "ref" => ref, "name" => name, "kind" => kind, "url" => url, "old" => old, **point, "metres" => apart(point, pin_point).round }
  end

  # Modern churches count only where no old one is found.
  def old_first(candidates) = candidates.any? { |candidate| candidate["old"] } ? candidates.select { |candidate| candidate["old"] } : candidates

  def named?(name, words)
    wanted = tokens(name.to_s.sub(/\(.*?\)/, "")) - GENERIC
    said = tokens(words)
    wanted.any? && wanted.all? { |token| said.any? { |word| same_word?(token, word) } }
  end

  def tokens(text) = text.downcase.scan(/[[:alpha:]]+/)

  # The same word, spelt within two letters: the first five letters alike, in words of five or more.
  def same_word?(one, other) = one == other || (one.size >= 5 && other.size >= 5 && one[0, 5] == other[0, 5] && (one.size - other.size).abs <= 2)

  # Candidates grouped into sites: each within SITE metres of its site's first record.
  def sites_of(candidates)
    candidates.sort_by { |candidate| candidate["metres"] }.each_with_object([]) do |candidate, sites|
      site = sites.find { |members| apart(members.first, candidate) <= SITE }
      site ? site << candidate : sites << [ candidate ]
    end
  end

  def found(site, candidates, rule, kind, area)
    members = candidates.select { |candidate| site.any? { |record| apart(record, candidate) <= SITE } }
    point = members.min_by { |candidate| [ candidate["source"] == "smr" ? 0 : 1, candidate["name"] ? 0 : 1, candidate["metres"] ] }
    name = (site + members).sort_by { |record| record["source"] == "smr" ? 0 : 1 }.filter_map { |record| record["name"] }.first
    why = rule == "named" ? "the book's words name it" : "the only #{kind} recorded within #{area}"
    { outcome: "found", rule:, name:, **point.slice("source", "ref", "url", "latitude", "longitude", "metres").symbolize_keys,
      reason: "At #{name || "the #{kind}"} (#{point['source'] == 'smr' ? 'SMR' : 'OpenStreetMap'} #{point['ref']}), #{point['metres']} m from #{@place.name}'s point: #{why}." }
  end

  def several(kind, sites, rule, area)
    names = sites.map { |site| site.filter_map { |record| record["name"] }.first || site.first["kind"] }
    return "The book's words name #{sites.size} #{kind.pluralize} within #{area}: #{names.to_sentence}." if rule == "named"

    "#{sites.size} #{kind.pluralize} stand within #{area}, and the book's words name none of them: #{names.uniq.first(6).to_sentence}."
  end

  def pin_point = { "latitude" => @pin.latitude.to_f, "longitude" => @pin.longitude.to_f }

  # Metres between two points, on a flat earth: good to a metre over a few kilometres.
  def apart(one, other)
    north = one["latitude"] - other["latitude"]
    east = (one["longitude"] - other["longitude"]) * Math.cos(one["latitude"] * Math::PI / 180)
    Math.sqrt(north**2 + east**2) * 111_320
  end
end

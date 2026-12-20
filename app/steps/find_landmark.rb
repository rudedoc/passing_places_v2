# Step 8 of 9. Finds the landmark a story's book names inside the place its pin stands for.
# Only the book's own words for where count, and only where they are found in the book: the
# type the model gave is not evidence. The point is an SMR record's where the site has one
# (CC BY 4.0), else OpenStreetMap's (ODbL). Several sites, or none, leave the story at its pin.
#
# By name first: a building or street whose name is the book's place name, by OpenStreetMap's
# or the SMR's name for it, an old name OpenStreetMap records (Sackville Street, now O'Connell
# Street), or its initials (the G.P.O.). Looked for in the pin's circle, or where Logainm gives
# only a county, in the county, where a name of one word counts only for an old record. A
# heritage-listed or historic record is preferred, then the most fully named. A street's stretches are one site, and the story is put in a circle holding it.
#
# Else by kind: a castle, abbey, church, churchyard, bridge, well, cross, round tower or town
# gate, the SMR's records (monuments) and OpenStreetMap's features (osm_features) of the kind
# within the pin's circle, and for a townland the SMR's records in that townland. A modern
# church counts only where no old one is found. Records within 150 m of each other are one
# site, mapped twice. A site is found when the book's words name it, every word of its name
# ("his own Castle of Trim" names Trim Castle; Dunsoughly and Dunsoghly are one word), or when
# it is the only site of that kind there. Words after "from" say where a story is not ("from
# church to the Cornmarket"), and a kind in a street's name names no landmark ("Abbey-street").
# The only one is not taken when the pin is the larger place, not the story's own (the only
# church near Tallaght is not Killsantan's), or a street named after a place (Saint Nessan's, a
# street in Howth, for St. Nessan's Church on Ireland's Eye), when only OpenStreetMap records it (it misses old
# sites), when the words put the story near it ("past the chapel"), or when they name the
# place's own chapel, not a church ("the chapel of Navan", "the new chapel"): that was mostly
# its Catholic chapel, built after the Penal Laws, and the SMR records sites before 1700. A
# saint's chapel or an antiquarian's is old (St. Catherine's of Fieldstown). Nor is the town's
# own chapel named by a ruin or old record named only by the town ("Kilskyre Church (ruins)"
# for "the new chapel of Kilskyre"): that is its old church; a church in use may be the chapel
# (Ringsend Church, for "St. Patrick's Roman Catholic Chapel, Ringsend"). A burial ground is no
# church or castle by its name ("Cathedral Cemetery"). A post box, car park or bike stand named
# for its street marks a stretch of the street, never a building. A street's name says which by
# all its words, a kind's too ("Abbey-street" is not a mural "On the Street"). A pin at a site, or
# wider than a parish, is not looked in.
class FindLandmark
  VERSION = "landmark-v10"
  LOOKED = %w[street townland settlement city feature parish].freeze
  SITE = 150 # metres
  FROM = /\bfrom\b[^,;.]*?(?=\bto\b|[,;.]|\z)/i # "from church to the Cornmarket", "a mile from the abbey"
  STREET = /\b(church|chapel|abbey|castle|bridge|well|cross|gate)[- ]?(street|lane|road|avenue|row|quay|square|terrace|place|hill)\b/i # "in Abbey-street"
  NEAR = /\b(?:near|nigh|opposite|past|beside|close to|adjoining|in the vicinity of|by the side of|yards (?:of|from)|as you go up to)\b[^,;.]*/i
  LATER_CHAPEL = /\b(?:new|present|late|parochial|parish|catholic|college)\s+chapel\b/i # "the new chapel of Kells"
  BURIAL = /\A(burial|historic:(grave_yard|cemetery|memorial))\z/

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
    county = @pin.precision == "county"
    return { outcome: "skipped", reason: "No point to look around." } unless @pin.pinned? || county
    return { outcome: "skipped", reason: "Pinned as a #{@pin.precision}: #{@pin.precision == 'site' ? 'nothing finer to find' : 'too wide to pick a landmark in'}." } unless county || LOOKED.include?(@pin.precision)

    name = @story.place_name if @story.place_name_found
    found = name && by_name(name, county)
    return found if found
    return { outcome: name ? "none" : "unnamed", words: name, reason: "No building or street named “#{name}” is recorded in County #{@place.name}." } if county

    words = [ (@story.place_name if @story.place_name_found), (@story.place_words if @story.place_words_found) ].compact.join(" ").gsub(FROM, "").gsub(STREET, "").squish
    return { outcome: "unnamed", reason: "None of the words for where were found in the book." } if words.blank?

    kind, (_, classes, osm_kinds, osm_names) = KINDS.find { |_, (pattern)| words.match?(pattern) }
    return { outcome: "unnamed", words:, reason: "The book's words for where (“#{words}”) name no landmark." } unless kind

    candidates = old_first(smr(classes) + osm(kind, osm_kinds, osm_names))
    later = kind == "church" && later_chapel?(words)
    named = candidates.select { |candidate| LandmarkName.named?(candidate["name"], words) && !(later && town_church?(candidate)) }
    pool, rule = named.any? ? [ named, "named" ] : [ candidates, "only_one" ]
    sites = Sites.around_first(pool, SITE)
    base = { kind:, words:, considered: candidates.map { |candidate| candidate.merge("named" => named.include?(candidate)) } }
    area = "#{@pin.radius} m of #{@place.name}'s point#{' or in its townland' if @pin.precision == 'townland'}"
    return base.merge(outcome: "none", reason: "The book's words name #{kind.start_with?(/[aeiou]/) ? "an" : "a"} #{kind} (“#{words}”), but none is recorded within #{area}.") if sites.empty?
    return base.merge(outcome: "several", reason: several(kind, sites, rule, area)) if sites.many?

    doubt = unsure(sites.first, candidates, kind, words) if rule == "only_one"
    return base.merge(outcome: "none", reason: "One #{kind} is recorded within #{area}, and the book's words (“#{words}”) do not name it: #{doubt}.") if doubt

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
  # (Our Lady's Well, a place of worship, is no church), and those found only by name.
  def osm(kind, kinds, names)
    others = KINDS.except(kind, *(CHURCHES if CHURCHES.include?(kind))).values.map(&:last)
    features = OsmFeature.landmarks.near(@pin.latitude, @pin.longitude, @pin.radius).where.not("kind LIKE 'named:%'").select do |feature|
      name = feature.name.to_s
      by_name = name.match?(names) && (kind == "churchyard" || !feature.kind.match?(BURIAL))
      (feature.kind.match?(kinds) || by_name) && (name.match?(names) || others.none? { |other| name.match?(other) })
    end
    features.reject { |feature| feature.kind == "worship" && !feature.tags["religion"].in?([ nil, "christian" ]) }.map do |feature|
      old = feature.tags.keys.intersect?(%w[historic ruins heritage]) || !%w[worship church].include?(feature.kind)
      candidate("osm", "#{feature.osm_type}/#{feature.osm_id}", feature.name, feature.kind, feature, feature.url, old:)
    end
  end

  # Records whose name, an old name or initials, is the book's place name: in the county, or the pin's circle.
  def by_name(name, county)
    osm = county ? OsmFeature.landmarks.where(county: @place.name) : OsmFeature.landmarks.near(@pin.latitude, @pin.longitude, @pin.radius)
    smr = (county ? Monument.where(county: @place.name.upcase) : Monument.near(@pin.latitude, @pin.longitude, @pin.radius)).located.where(source: "smr")
    street = Place.street_name?(name)
    candidates = { "osm" => osm, "smr" => smr }.flat_map do |source, records|
      records.named(name, around: [ @place.name ], old_only: county && LandmarkName.one_word?(name)).filter_map do |record, given, score|
        next if street && !LandmarkName.every_word?(given, name, around: [ @place.name ])
        next if (fixture = record.try(:fixture?)) && !street

        ref = source == "smr" ? record.ref : "#{record.osm_type}/#{record.osm_id}"
        candidate(source, ref, given, fixture ? "named:street" : record.kind, record, record.url, old: record.old?).merge("now" => record.name, "score" => score)
      end
    end
    return if candidates.empty?

    pool = old_first(candidates)
    sites = Sites.chained(pool.select { |candidate| candidate["score"] == pool.pluck("score").max }, SITE)
    where = county ? "in County #{@place.name}" : "within #{@pin.radius} m of #{@place.name}'s point"
    base = { rule: "name", words: name, considered: candidates }
    return base.merge(outcome: "several", reason: "#{sites.size} places #{where} bear the book's name “#{name}”: #{sites.map { |site| site.first['name'] }.uniq.to_sentence}.") if sites.many?

    base.merge(named_site(sites.first, name, where))
  end

  # A building at its record's point; a street, renamed or not, in a circle holding all its stretches.
  def named_site(site, name, where)
    street = site.all? { |record| record["kind"] == "named:street" }
    middle = %w[latitude longitude].index_with { |axis| site.sum { |record| record[axis] } / site.size }
    point = street ? site.min_by { |record| apart(record, middle) } : site.min_by { |record| [ record["source"] == "smr" ? 0 : 1, -record["score"], record["ref"] ] }
    now = site.filter_map { |record| record["now"] }.uniq - [ name ]
    how = LandmarkName.initials(name) ? "its initials" : (site.any? { |record| record["name"] == record["now"] } ? "its name" : "an old name of it")
    label = street ? name : point["name"]
    { outcome: "found", kind: street ? "street" : "building", name: label, radius: street ? site.map { |record| apart(point, record) }.max.round + Pin::DOUBT["street"] : 0,
      **point.slice("source", "ref", "url", "latitude", "longitude", "metres").symbolize_keys,
      reason: "#{street ? 'On' : 'At'} #{label}#{" (now #{now.to_sentence})" if now.any? && how != "its name"}, #{point['source'] == 'smr' ? 'SMR' : 'OpenStreetMap'} #{point['ref']}#{" and #{site.size - 1} more" if site.many?}, #{where}: the book's “#{name}” is #{how}." }
  end

  def candidate(source, ref, name, kind, row, url, old:)
    point = { "latitude" => row.latitude.to_f, "longitude" => row.longitude.to_f }
    { "source" => source, "ref" => ref, "name" => name, "kind" => kind, "url" => url, "old" => old, **point, "metres" => (apart(point, pin_point).round if @pin.pinned?) }
  end

  # Modern churches count only where no old one is found.
  def old_first(candidates) = candidates.any? { |candidate| candidate["old"] } ? candidates.select { |candidate| candidate["old"] } : candidates

  def found(site, candidates, rule, kind, area)
    members = candidates.select { |candidate| site.any? { |record| apart(record, candidate) <= SITE } }
    point = members.min_by { |candidate| [ candidate["source"] == "smr" ? 0 : 1, candidate["name"] ? 0 : 1, candidate["metres"] ] }
    name = (site + members).sort_by { |record| record["source"] == "smr" ? 0 : 1 }.filter_map { |record| record["name"] }.first
    why = rule == "named" ? "the book's words name it" : "the only #{kind} recorded within #{area}"
    { outcome: "found", rule:, name:, **point.slice("source", "ref", "url", "latitude", "longitude", "metres").symbolize_keys,
      reason: "At #{name || "the #{kind}"} (#{point['source'] == 'smr' ? 'SMR' : 'OpenStreetMap'} #{point['ref']}), #{point['metres']} m from #{@place.name}'s point: #{why}." }
  end

  # Why the only site of its kind may not be the one the book means, or nil.
  def unsure(site, candidates, kind, words)
    choice = @pin.choice
    if choice.lookup.larger_place? || choice.rule.to_s.split("+").include?("far")
      "the story is pinned at the larger place the book gives, not at its own"
    elsif @pin.precision != PinPlace.precision_of(@place.category) && PinPlace.precision_for(@place) == @pin.precision
      "the story is pinned at a street named after a place, which may stand elsewhere"
    elsif candidates.none? { |candidate| candidate["source"] == "smr" && site.any? { |record| apart(record, candidate) <= SITE } }
      "only OpenStreetMap records it, and it does not record every old #{kind}"
    elsif words.scan(NEAR).any? { |clause| clause.match?(KINDS[kind][0]) }
      "they put the story near the #{kind}, not at it"
    elsif kind == "church" && later_chapel?(words)
      "they name the place's own chapel, mostly a Catholic chapel built after the Penal Laws, and the SMR records churches before 1700"
    end
  end

  def later_chapel?(words) = !words.match?(/\bchurch/i) && (words.match?(LATER_CHAPEL) || own_chapel?(words))

  # A ruin or old record, no church in use, named by the story's own place and no more: “Kilskyre Church (ruins)”.
  def town_church?(candidate)
    !%w[worship church].include?(candidate["kind"]) && candidate["name"].to_s.gsub(/\(.*?\)|\b(?:the|old|church|chapel|ruins?)\b/i, " ").squish.casecmp?(@story.place_name.to_s.squish)
  end

  def own_chapel?(words)
    @story.place_name.present? && words.match?(/\bchapel\s+of\s+(?:the\s+)?#{Regexp.escape(@story.place_name)}\b/i)
  end

  def several(kind, sites, rule, area)
    names = sites.map { |site| site.filter_map { |record| record["name"] }.first || site.first["kind"] }
    return "The book's words name #{sites.size} #{kind.pluralize} within #{area}: #{names.to_sentence}." if rule == "named"

    "#{sites.size} #{kind.pluralize} stand within #{area}, and the book's words name none of them: #{names.uniq.first(6).to_sentence}."
  end

  def pin_point = { "latitude" => @pin.latitude.to_f, "longitude" => @pin.longitude.to_f }

  def apart(one, other) = Sites.apart(one, other)
end

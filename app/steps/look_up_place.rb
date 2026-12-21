# Step 5 of 9. Asks Logainm for every place that answers to a story's place
# name. It tries the name as the book writes it, then plainer forms of it
# ("the Castle of Trim", "Castle of Trim", "Trim"; "St." spelled "Saint" and
# "Lower Dominick Street" as "Dominick Street Lower", as Logainm spells them),
# then the other names the book gives the place, and stops at the first that
# finds anything. An other name that is the place name made longer ("Lower
# Dominick Street" for "Dominick Street") is the more exact, so it goes first.
# If none is found, it tries them respelt, each doubled letter single in turn and
# hyphens dropped ("Glennasmole", Logainm's Glenasmole), the old ways of writing a
# sound ("Skryne", Logainm's Skreen), two words often one ("New Grange"), and an Old
# Irish spelling as Logainm writes the Irish name ("Temair", Teamhair). Then the larger place the book
# puts the story in ("Dublin" for Sackville Street): a coarser answer, never a
# finer one, and marked as the larger place so the choice can say so. Last, the
# book's county, if OpenStreetMap holds a building or street there by the book's
# name for the place (the College of Surgeons): Logainm still says where the
# county is, and FindLandmark may find the building in it.
#
# Whatever Logainm answers, if OpenStreetMap gives one of the book's names as an
# old name of a town ("Kingstown", now Dún Laoghaire), Logainm is asked for the
# town by today's name, and its town within 2 km of OpenStreetMap's is added,
# marked so that the choice can prefer it. Every name tried is saved. It chooses
# nothing.
#
# When the name is found and the book gives a larger place too, Logainm is
# asked for the larger place, apart from the candidates: the choice measures how
# far each candidate lies from it (Saint Anne's in the city, for a monastery in
# Tallaght), and may fall back on it. "The parish of Lucan" is asked as Lucan.
#
# A name the book does not contain is not looked up: the model supplied it,
# and that is not evidence of where anything is. Nor is an other name with no
# capital letter: "the island" describes Rhodes, and does not name it. Nor is
# a name read from an index or a chapter's contents (Passage#index?): "Mullingar ...
# Wesley at, ii., 81"; "Skirmish at Narraghmore. — The rebels enter Ballitore. —"; nor
# a story whose quote is a line of a register (Story#register_line?): "13. Skreen, none."
class LookUpPlace
  VERSION = "lookup-v14"
  GENERIC = %w[castle abbey church churchyard priory friary cathedral monastery house demesne lands fair barrack barracks
               bridge island lake well fort county city].freeze
  SIDES = %w[lower upper middle north south east west].freeze
  TOWNS = [ "city", "town", "village", "population centre", "locality" ].freeze
  TODAY_KM = 2
  UNIT_OF = /\A(the\s+)?(parish|barony)\s+of\s+|\s+(parish|barony)\z/i
  # Old spellings of a sound, each changed at one place in turn: Monasterboyce, Ballimore,
  # Kildalky, Castlekieran, Ouldbridge, Skryne and Kilskyre, Colpe and Donnybrooke.
  SOUNDS = [ [ /y/i, "i" ], [ /i/i, "y" ], [ /y\b/i, "ey" ], [ /ie/i, "ee" ], [ /ou/i, "o" ], [ /y([nrl])e\b/i, 'ee\1' ], [ /e\b/i, "" ] ].freeze
  # Two words a name often joins: New Grange, Black Rock, Kings Town.
  JOINS = /\A(New|Old|Black|White|Green|Kings|Mount) (\p{Lu}\p{Ll}+)\z/
  # Old Irish spellings the books use, as Logainm writes the place's Irish name today.
  OLD_IRISH = { "temair" => "Teamhair", "temur" => "Teamhair", "tailltiu" => "Tailtin", "taillten" => "Tailtin",
                "sliabh na caillighe" => "Sliabh na Caillí" }.freeze

  def self.call(story, client: Logainm.new) = new(story, client).call

  def initialize(story, client)
    @story = story
    @client = client
  end

  def call
    Lookup.where(story: @story).delete_all
    Lookup.create!(story: @story, lookup_version: VERSION, **search)
  end

  # Plainer forms of a name, most specific first.
  def self.variants(name)
    name = name.squish
    plain = name.sub(/\Athe\s+/i, "")
    generic = GENERIC.join("|")
    bare = plain.sub(/\A(#{generic})\s+of\s+/i, "").sub(/\s+(#{generic})\z/i, "").sub(/\A(county|co\.?)\s+/i, "")
    forms = [ name, plain, bare ].flat_map { |form| [ form, form.sub(/\A(#{SIDES.join('|')})\s+(.+)\z/i, '\2 \1') ] }
    forms.flat_map { |form| [ form, form.gsub(/\bSt\.?\s+/, "Saint ") ] }.reject(&:blank?).uniq(&:downcase)
  end

  # Other spellings of a name: each doubled letter made single in turn, hyphens
  # dropped, an old "-agh" ending as "-a" (Clonsillagh, Logainm's Clonsilla), each
  # old spelling of a sound (SOUNDS), two words as one, and an Old Irish spelling.
  def self.respellings(name)
    doubles = name.enum_for(:scan, /([[:alpha:]])\1/i).map { Regexp.last_match.begin(0) }
    singles = doubles.map { |at| name.dup.tap { |respelt| respelt.slice!(at) } }
    sounds = SOUNDS.flat_map { |pattern, with| changes(name, pattern, with) }
    joined = name.sub(JOINS) { "#{Regexp.last_match(1)}#{Regexp.last_match(2).downcase}" }
    [ *singles, name.delete("-"), name.tr("-", " "), *[ name, *singles ].map { |form| form.sub(/agh\b/i, "a") },
      *sounds, joined, OLD_IRISH[name.tr("-", " ").squish.downcase] ].compact.uniq - [ name ]
  end

  # The name with one match of the pattern changed, for each match in turn.
  def self.changes(name, pattern, with)
    name.enum_for(:scan, pattern).map do
      match = Regexp.last_match
      "#{name[0...match.begin(0)]}#{match[0].sub(pattern, with)}#{name[match.end(0)..]}"
    end
  end

  private

  def search
    return { status: "no_name" } if @story.place_name.blank?
    return { status: "name_not_in_text" } unless @story.place_name_found
    return { status: "in_index" } if @story.extraction.passage.index?
    return { status: "in_register" } if @story.register_line?

    longer, others = Array(@story.other_names).grep(/\p{Lu}/).partition { |name| TextMatch.words_in?(@story.place_name, name) }
    names, queries = [ *longer, @story.place_name, *others ], []
    today = today(names, queries)
    found = ask(names, queries) || ({ status: "found", queries: } if today.any?) ||
            ask(names.flat_map { |name| self.class.respellings(name) }, queries, "respelt" => true) ||
            (@story.within_found && ask([ @story.within ], queries, "larger" => true)) ||
            in_county(queries)
    around(queries) if found && @story.within_found && !queries.last["larger"]
    found ? found.merge(logainm_ids: (today + found[:logainm_ids].to_a).uniq) : { status: "not_found", queries: }
  end

  # Logainm's places by the larger place the book gives, saved apart from the candidates.
  def around(queries)
    self.class.variants(@story.within.sub(UNIT_OF, "")).each do |query|
      ids = PlaceSearch.logainm_ids_for(query, client: @client)
      return queries << { "query" => query, "count" => ids.size, "around" => true, "logainm_ids" => ids } if ids.any?
    end
  end

  # Logainm's town by today's name, for a book's name OpenStreetMap gives as its old name.
  def today(names, queries)
    OsmFeature.towns.flat_map do |town|
      old = names.find { |name| town.old_names.any? { |one| one.casecmp?(name) } } or next []
      ids = Place.where(logainm_id: PlaceSearch.logainm_ids_for(town.name, client: @client), category: TOWNS)
                 .select { |place| place.located? && place.kilometres_to(town) <= TODAY_KM }.map(&:logainm_id)
      queries << { "query" => town.name, "count" => ids.size, "old_name" => old, "logainm_ids" => ids,
                   "via" => "OpenStreetMap gives “#{old}” as an old name of #{town.name} (#{town.osm_type}/#{town.osm_id})" }
      ids
    end
  end

  # The book's county, if OpenStreetMap holds a building or street in it by the book's name
  # for the place, or for the larger place the book gives.
  def in_county(queries)
    names = [ @story.place_name, (@story.within if @story.within_found) ].compact
    @story.book.counties.each do |county|
      feature, given = names.lazy.filter_map { |name| OsmFeature.landmarks.where(county:).named(name, around: [ county ], old_only: LandmarkName.one_word?(name)).first }.first
      next unless feature

      via = "OpenStreetMap holds “#{given}” (#{feature.osm_type}/#{feature.osm_id}) in County #{county}"
      found = ask([ county ], queries, "larger" => true, "via" => via)
      return found if found
    end
    nil
  end

  def ask(names, queries, marks = {})
    names.flat_map { |name| self.class.variants(name) }.uniq(&:downcase).each do |query|
      next if queries.any? { |asked| asked["query"].casecmp?(query) }

      ids = PlaceSearch.logainm_ids_for(query, client: @client)
      queries << { "query" => query, "count" => ids.size, **marks }
      return { status: "found", queries:, logainm_ids: ids } if ids.any?
    end
    nil
  end
end

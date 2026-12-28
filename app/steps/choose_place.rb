# Step 6 of 9. Chooses one of a story's candidate places, or none. Each rule
# narrows the candidates, in this order, and every candidate it drops is saved
# with the reason:
#
#   within     keep those that Logainm puts inside the larger place the book
#              names for the story ("near Killarney", "Co. Kerry"; an old county
#              name is read as today's: "King's County" is Offaly), less the
#              story's own name ("Clondalkin parish" for Clondalkin). If any is
#              inside it, the book's counties are not asked: Thomond Bridge is in
#              Limerick, whatever counties the book is about.
#   diocese    in a book about the diocese of Meath, "Meath" is the diocese, which
#              takes in Westmeath and part of Offaly; "County Meath" is the county.
#              A diocese is made of parishes, so of the candidates in the book's
#              counties keep those in a county with a parish of the name (Mayne, a
#              parish in Westmeath, not a townland in Meath; Tara, not a townland
#              in Offaly), else those in County Meath.
#   near       if none is inside it, drop those more than NEAR_KM from every place
#              Logainm has by the larger place's name in the book's counties, or
#              with no point to measure, but not a town by the book's own name
#              (Bray, for Blackrock). If that
#              drops all, the larger place is chosen from instead: a monastery of
#              St Anne's in Tallaght is not Saint Anne's parish in the city.
#   county     otherwise, if the book's own words for where name a county
#              ("in the Phoenix Park, near Dublin"), keep those in it: what the
#              book says of the story beats what the book is about (county_named).
#   book area  otherwise keep those in the counties the book is about. If none
#              is, keep a city, town or county elsewhere (a parliament held in
#              Dublin, in a book about Meath): a townland elsewhere is a namesake
#              (the Pigeonhouse in Offaly), so with none of those, choose none.
#              Nor is a town elsewhere chosen when towns of the name lie in two
#              counties (Aughrim, Galway or Wicklow), or where the book's words
#              make the name a river, lake, hill or island ("the Shannon" is not
#              Shannon town: the model's kind of place is not evidence); nor, when
#              the book gives no larger place, only townlands, or only a parish, in
#              the book's counties where the name is a town outside them (Baldoyle,
#              Cavan, Clonmel; Hacketstown, a parish in Wicklow and a town in
#              Carlow): the book does not say which.
#   all Ireland in a book with no counties, about all of Ireland, when the book
#              gives no larger place: a townland alone is not chosen, for Ireland
#              has some 60,000 and places abroad share their names (Oxford, a
#              townland in Mayo; Breda, in Down). Nor, for the same reason, a street,
#              bridge, church site or saint's parish alone: "Bryan's bridge" on the
#              Shannon is not a bridge of the name in Donegal, nor "St. Patrick's
#              church" in Dublin a church site in Leitrim. Where a city or town of the name
#              is a candidate, a townland is kept only in its county and within
#              SAME_PLACE_KM of it, the town's own (Galway is the city, not a
#              townland in Limerick; Dromore the town, not a townland 34 km off).
#   old name   keep the town the book's name is an old name of (LookUpPlace):
#              "Kingstown" is Dún Laoghaire, not a townland called Kingstown.
#   county word if the book's name says County ("the County Wicklow"), keep the county.
#   type       keep those whose Logainm category is the kind of place the book
#              says it is (a castle, a lake), if any are; a parish, if the book's
#              words say "the parish of" the name (a church in the parish of
#              Donnybrook is not in Donnybrook village).
#   not street drop streets, which mostly bear the name of the place they were
#              named after, unless the story is about a street.
#   not modern drop modern administrative areas (an electoral division, a
#              municipal district), named after a town but no place a story
#              in a book happened: their point can lie far from the town's.
#   same place if what is left is one place in several units (Castleknock is a
#              barony, a parish, a townland and a village, all within 5 km),
#              keep its settlement, else its parish, else its townland.
#
# One candidate left is chosen. More than one is ambiguous, and none is chosen:
# namesakes in different parts of a county (four Jamestowns in Dublin) stay so.
# Nor is a lone street chosen for a story not about a street when a place of
# the same name was a candidate: the street is named after that place, dropped
# by a rule above (Knockmaroon, near Dublin, was put on a street in Meath).
# Nor is a street outside the city the book names, when the book's name is a
# street's: Logainm writes the city's streets with their part (Dominick Street
# Lower and Upper), so the book's "Dominick-street" finds only Dún Laoghaire's,
# and its "Abbey-street" Howth's. The city is chosen: the street is in it.
# For the larger place (Logainm has none by the story's own name: the one the
# book gives, or the book's county where OpenStreetMap holds the name), within is
# skipped, type keeps a town, parish, barony or county, and a county beats its
# namesakes: "Dublin" may be the city or the county, and the county holds both.
# A town is chosen so only when the book's words for where, or the quote, name
# it: a town taken from a heading is not where a story in its hills happened
# (Mount Venus is 5 km from Tallaght).
class ChoosePlace
  VERSION = "choose-v18"

  TYPE_CATEGORIES = {
    "town or village" => [ "town", "village", "city", "population centre", "locality" ],
    "townland" => [ "townland", "sub-townland" ],
    "parish" => [ "civil parish" ],
    "barony" => [ "barony" ],
    "county" => [ "county", "administrative county" ],
    "castle" => [ "castle" ],
    "church or abbey" => [ "ecclesiastical site", "graveyard, cemetery, burial ground" ],
    "house or demesne" => [ "house" ],
    "holy well" => [ "well" ],
    "ancient monument" => [ "monument", "cairn", "enclosure", "tomb", "cave(s), souterrain(s)" ],
    "lake" => [ "lake or lakes" ],
    "river" => [ "river" ],
    "mountain or hill" => [ "mountain or mountain range", "hill or hills" ],
    "island" => [ "island or archipelago" ],
    "coast or bay" => [ "bay", "promontory", "point", "strand", "cliff or cliffs", "harbour", "estuary" ],
    "valley or pass" => [ "valley", "pass" ],
    "street or building" => [ "street", "road", "bridge", "man-made feature", "quay, pier, wharf" ]
  }.freeze

  LARGER_CATEGORIES = [ *TYPE_CATEGORIES["town or village"], "civil parish", "barony", "county", "administrative county" ].freeze
  ELSEWHERE = [ "city", "town", "county" ].freeze
  NATURAL = /\b(?:rivers?|stream|lough|lake|mountains?|hills?|island|isle|bay)\b/i
  OLD_COUNTIES = { /\bKing[’']?s County\b/i => "Offaly", /\bQueen[’']?s County\b/i => "Laois", /\bLeix\b/i => "Laois" }.freeze
  STREETS = [ "street", "road" ].freeze
  COMMON = [ *STREETS, "bridge", "ecclesiastical site" ].freeze # small places Ireland has many namesakes of
  MODERN_AREAS = [ "electoral division", "municipal district", "borough district" ].freeze
  UNITS = [ [ "population centre", "town", "village", "city", "locality" ], [ "civil parish" ], [ "townland", "sub-townland" ] ].freeze
  SAME_PLACE_KM = 5
  NEAR_KM = 8
  UNMEASURED = [ "county", "administrative county", "barony" ].freeze
  COUNTY_WORD = /\A(the\s+)?(county|co\.)\s|\scounty\z/i

  NOTHING_TO_CHOOSE = {
    "no_name" => "The story names no place.",
    "name_not_in_text" => "The place name is not in the book, so it was not looked up.",
    "not_found" => "Logainm has no place by that name.",
    "in_index" => "The story was read from an index, not the book's prose, so its place was not looked up.",
    "in_register" => "The story's quote is a line of a register (a day, a parish, a count), not a story, so its place was not looked up."
  }.freeze

  def self.call(lookup) = new(lookup).call

  def initialize(lookup)
    @lookup = lookup
    @story = lookup.story
    @book = @story.book
  end

  def call
    Choice.where(lookup: @lookup).delete_all
    Choice.create!(lookup: @lookup, choose_version: VERSION, **decide)
  end

  private

  def decide
    return none(@lookup.status, NOTHING_TO_CHOOSE.fetch(@lookup.status)) unless @lookup.status == "found"

    places = candidates = @lookup.candidates.to_a
    larger = @lookup.larger_place?
    @considered = places.map { |place| { "logainm_id" => place.logainm_id, "name" => place.name, "category" => place.category, "county" => place.county } }
    rules = []
    inside = []

    diocese = !larger && @story.within_found && diocese?(@story.within)
    if !larger && @story.within_found && !diocese
      inside = places.select { |place| inside?(place, @story.within) }
      places, rules = narrow(places, inside, rules, "within", "not inside “#{@story.within}”") if inside.any?
      places, rules, larger = near(places, rules) if inside.empty? && around.any?
    end

    if diocese
      in_see = places.select { |place| @book.counties.include?(county_of(place)) }
      counties = in_see.select { |place| place.category == "civil parish" }.filter_map(&:county).uniq.presence || [ see_name ]
      kept = in_see.select { |place| counties.include?(county_of(place)) }
      places, rules, inside = *narrow(places, kept, rules, "diocese", "not in a county of the diocese with a parish of the name"), kept if kept.any?
    end

    if inside.empty? && (named = places.select { |place| county_named?(place) }).any?
      places, rules = narrow(places, named, rules, "county_named", "not in the county the book's words name")
    elsif inside.empty? && @book.counties.any?
      area = @book.counties.to_sentence(two_words_connector: " or ", last_word_connector: " or ")
      in_area = places.select { |place| @book.counties.include?(county_of(place)) }
      towns = (places - in_area).select { |place| TYPE_CATEGORIES["town or village"].include?(place.category) }
      unsure = elsewhere(in_area, towns, area, rules.empty?)
      return none(*unsure) if unsure

      rule, why = in_area.any? ? [ "book_area", "not in #{area}" ] : [ "city_elsewhere", "not in #{area}, nor a city, town or county" ]
      in_area = places.select { |place| ELSEWHERE.include?(place.category) } if in_area.empty?
      places, rules = narrow(places, in_area, rules, rule, why)
      return none("outside_book_area", "No candidate lies in the counties the book is about, and none is a city, town or county.") if places.empty?
    elsif inside.empty? && !larger && !(@story.within_found && around.any?)
      if places.all? { |place| UNITS.last.include?(place.category) }
        return none("ambiguous", "Logainm's “#{@story.place_name}” #{places.one? ? 'is a townland' : 'are all townlands'}, and the book, about all of Ireland, " \
                                 "gives no larger place: a townland's name alone does not say which, nor that it is in Ireland.")
      end
      if places.all? { |place| common?(place) }
        return none("ambiguous", "Logainm's “#{@story.place_name}” #{places.one? ? "is a #{places.first.category}" : "are all streets, bridges, church sites or saints' parishes"}, " \
                                 "and the book, about all of Ireland, gives no larger place: Ireland has many of the kind and name, and the book does not say which.")
      end

      places, rules = narrow(places, places - stray_townlands(places), rules, "all_ireland", "a townland of the name, not the town's own, in a book about all of Ireland")
    end

    today = @lookup.queries.select { |query| query["old_name"] }
    if (towns = places.select { |place| today.any? { |query| query["logainm_ids"].include?(place.logainm_id) } }).any?
      places, rules = narrow(places, towns, rules, "old_name", "not the town the book's name is an old name of")
    end

    if COUNTY_WORD.match?(@story.place_name) && (counties = places.select { |place| place.category == "county" }).any?
      places, rules = narrow(places, counties, rules, "county_word", "not the county: the book says “#{@story.place_name}”")
    end

    parish = parish_named? && places.any? { |place| place.category == "civil parish" }
    categories = parish ? TYPE_CATEGORIES["parish"] : larger ? LARGER_CATEGORIES : TYPE_CATEGORIES[@story.place_type]
    if categories && (larger || places.size > 1)
      typed = places.select { |place| categories.include?(place.category) }
      return none("not_found", "#{@far ? "Logainm's “#{@story.place_name}” lie far from “#{@story.within}”" : "Logainm has no “#{@story.place_name}”"}, nor a town, parish, barony or county “#{@lookup.queries.last['query']}”.") if larger && typed.empty?

      places, rules = narrow(places, typed, rules, "type", parish ? "not the parish the book's words name" : larger ? "not a town, parish, barony or county" : "not a #{@story.place_type}") if typed.any?
    end

    if larger && (county = places.find { |place| place.category == "county" })
      places, rules = narrow(places, [ county ], rules, "county", "the county #{county.name} holds its namesakes; the book does not say which it means")
    end

    if places.size > 1 && @story.place_type != "street or building"
      others = places.reject { |place| STREETS.include?(place.category) }
      places, rules = narrow(places, others, rules, "not_street", "a street named after the place") if others.any?
    end

    if places.size > 1
      historic = places.reject { |place| MODERN_AREAS.include?(place.category) }
      places, rules = narrow(places, historic, rules, "not_modern", "a modern administrative area") if historic.any?
    end

    if places.size > 1 && one_place?(places)
      unit = UNITS.lazy.map { |categories| places.select { |place| categories.include?(place.category) } }.find(&:one?)
      places, rules = narrow(places, unit, rules, "same_place", "another unit of the same place as #{describe(unit.first)}") if unit
    end

    return none("ambiguous", "#{places.size} candidates remain: #{places.map { |place| describe(place) }.join('; ')}.") unless places.one?

    chosen = places.first
    if larger && UNITS.first.include?(chosen.category) && !larger_said?
      return none("larger_unsaid", "Logainm has no “#{@story.place_name}”#{' near the larger place' if @far}, and the book's words for where do not name the town “#{@story.within}”: " \
                                   "the story happened somewhere near it, not at its point.")
    end

    if (namesake = named_after(chosen, candidates))
      @considered.find { |entry| entry["logainm_id"] == chosen.logainm_id }.merge!("dropped_by" => "named_after", "why" => "a street named after #{describe(namesake)}")
      return none("named_after", "Only a street is left, and #{describe(namesake)} bears its name: the street is named after it, and the story is not about a street.")
    end

    if (city = city_missed(chosen))
      @considered.find { |entry| entry["logainm_id"] == chosen.logainm_id }.merge!("dropped_by" => "city_street", "why" => "not in the city the book names")
      @considered << { "logainm_id" => city.logainm_id, "name" => city.name, "category" => city.category, "county" => city.county }
      return { logainm_id: city.logainm_id, rule: [ *rules, "city_street" ].join("+"), considered: @considered,
               reason: "Chose #{describe(city)}: the book's “#{@story.place_name}” is a street in “#{@story.within}”, and Logainm's one left, #{describe(chosen)}, is not in the city." }
    end

    why = rules.any? ? "the one candidate left after #{rules.join(', then ')}" : "the only candidate"
    old = today.find { |query| query["logainm_ids"].include?(chosen.logainm_id) }
    why = "#{old['via']}; #{why}" if old
    why = "Logainm has no “#{@story.place_name}”, so #{@lookup.queries.last['via'] ? "the book's county: #{@lookup.queries.last['via']}" : "the larger place the book gives, “#{@story.within}”"}; #{why}" if larger && !@far
    why = "Logainm's places named “#{@story.place_name}” all lie far from “#{@story.within}”, so the larger place the book gives; #{why}" if @far
    { logainm_id: chosen.logainm_id, rule: rules.any? ? rules.join("+") : "only_candidate", considered: @considered,
      reason: "Chose #{describe(chosen)}: #{why}." }
  end

  # A reason to choose none at the book's area, or nil: a town outside it is not
  # certain when towns of the name lie in two counties, or when the book's words
  # make the story's own name a natural feature (the larger place's town may still
  # be chosen); nor are townlands inside it, or a parish alone, when the book gives
  # no larger place: a parish with a townland of the name is a place (Kilberry).
  def elsewhere(in_area, towns, area, unplaced)
    name = "“#{@story.place_name}”"
    if in_area.empty? && !@lookup.larger_place? && natural?
      [ "outside_book_area", "No candidate lies in #{area}, and the book's words make #{name} a river, lake, hill or island, no town elsewhere." ]
    elsif in_area.empty? && (counties = towns.filter_map(&:county).uniq).size > 1
      [ "ambiguous", "No candidate lies in #{area}, and towns named #{name} lie in #{counties.to_sentence}: the book does not say which." ]
    elsif unplaced && towns.any? && (unit = { "townland" => UNITS.last, "parish" => UNITS[1] }.find { |_, kinds| in_area.any? && in_area.all? { |place| kinds.include?(place.category) } })
      [ "ambiguous", "Logainm's #{name} in #{area} is a #{unit.first}, and #{describe(towns.first)} is a town: the book does not say which." ]
    end
  end

  # Where a city or town of the name is a candidate, the townlands that are not its own: a town's own
  # townland lies in its county, within SAME_PLACE_KM of it.
  def common?(place) = COMMON.include?(place.category) || (place.category == "civil parish" && place.name.to_s.match?(/\A(?:St\.?|Saint)\s/))

  def stray_townlands(places)
    towns = places.select { |place| [ "city", "town" ].include?(place.category) }
    return [] if towns.empty?

    places.select { |place| UNITS.last.include?(place.category) && towns.none? { |town| own_townland?(place, town) } }
  end

  def own_townland?(townland, town)
    townland.county == town.county && townland.located? && town.located? && townland.kilometres_to(town) <= SAME_PLACE_KM
  end

  # The book's words make the name a river, lake, hill or island: a kind in the name or beside it
  # ("the river Shannon", "Lough Dan"), or a name of one word written with "the" before it each time.
  def natural?
    name = @story.place_name.to_s
    words = name.scan(/[\p{L}\p{N}]+/).map { |word| Regexp.escape(word) }.join("[^[:alnum:]]+")
    text = @story.extraction.passage.text.to_s
    return true if name.match?(NATURAL) || text.match?(/#{NATURAL}\s+(?:the\s+)?#{words}\b|\b#{words}\s+#{NATURAL}/i)
    return false unless name.match?(/\A\p{Lu}[\p{L}'’-]+\z/)

    before = text.scan(/(\b\w+\W+)?\b#{words}\b/i).flatten
    before.any? && before.all? { |word| word.to_s.match?(/\Athe\W+\z/i) }
  end

  # Logainm's places by the larger place the book gives (LookUpPlace), that have a
  # point that says where the place is, in the book's counties if it has any.
  def around
    @around_places ||= begin
      query = @lookup.queries.find { |asked| asked["around"] }
      places = query ? Place.where(logainm_id: query["logainm_ids"]).select { |place| place.located? && UNMEASURED.exclude?(place.category) } : []
      @book.counties.any? ? places.select { |place| @book.counties.include?(place.county) } : places
    end
  end

  def near(places, rules)
    near = places.select { |place| own_town?(place) || (place.located? && around.any? { |other| place.kilometres_to(other) <= NEAR_KM }) }
    why = "more than #{NEAR_KM} km from “#{@story.within}”, and not inside it"
    return [ *narrow(places, near, rules, "near", why), false ] if near.any?

    narrow(places, [], rules, "far", why)
    candidates = Place.where(logainm_id: @lookup.queries.find { |asked| asked["around"] }["logainm_ids"]).to_a
    @considered.reject! { |entry| candidates.map(&:logainm_id).include?(entry["logainm_id"]) }
    @considered += candidates.map { |place| { "logainm_id" => place.logainm_id, "name" => place.name, "category" => place.category, "county" => place.county } }
    @far = true
    [ candidates, rules + [ "far" ], true ]
  end

  # A town by the book's own name for the place, wherever the larger place is.
  def own_town?(place)
    LookUpPlace::TOWNS.include?(place.category) && [ @story.place_name, *@story.other_names ].compact.any? { |name| name.casecmp?(place.name) }
  end

  # The book's words for where, or the quote, name the larger place.
  def larger_said? = [ (@story.place_words if @story.place_words_found), (@story.quote if @story.quote_found) ].any? { |words| TextMatch.words_in?(@story.within, words) }

  # The book's words say the parish of the name Logainm answered ("in the parish of Donnybrook").
  def parish_named?
    asked = @lookup.queries.reject { |query| query["around"] || query["old_name"] || query["count"].to_i.zero? }.last
    @story.place_words_found && asked && TextMatch.words_in?("parish of #{asked['query']}", modern(@story.place_words).gsub(/\bSt\.?\s+/, "Saint "))
  end

  def narrow(places, kept, rules, rule, why)
    dropped = places - kept
    return [ places, rules ] if dropped.empty?

    dropped.each { |place| @considered.find { |entry| entry["logainm_id"] == place.logainm_id }.merge!("dropped_by" => rule, "why" => why) }
    [ kept, rules + [ rule ] ]
  end

  # The city the book's words for the larger place name, when the book's name is a street's and the
  # street chosen is not in it.
  def city_missed(chosen)
    return if @lookup.larger_place? || !@story.within_found || STREETS.exclude?(chosen.category) || !Place.street_name?(@story.place_name)

    city = Place.city_named(@story.within)
    city if city && !chosen.containers.include?({ "name" => city.name, "category" => "city" })
  end

  # A place, not a street, of the street's own name, when the story is not about a street.
  def named_after(chosen, candidates)
    return unless STREETS.include?(chosen.category) && @story.place_type != "street or building"

    candidates.find { |place| STREETS.exclude?(place.category) && place.name.casecmp?(chosen.name) }
  end

  # The book's words for where the story happened, less its own place name, name the place's county.
  def county_named?(place)
    return false unless @story.place_words_found && (county = county_of(place))

    words = @where ||= not_own(@story.place_words)
    see?(county) ? words.match?(/\b(?:county|co\.)\s+(?:of\s+)?#{county}\b/i) : TextMatch.words_in?(county, words)
  end

  # A book about a diocese means it by the county's name: “Meath” in a history of the diocese of Meath.
  def diocese?(words) = (see = see_name) && words.to_s.squish.match?(/\A(?:the\s+)?(?:diocese\s+of\s+)?#{see}\z/i)
  def see?(county) = see_name&.casecmp?(county)
  def see_name = @book.title[/\bdiocese of (\p{L}+)/i, 1]

  # Words for where, less the story's own names: “Clondalkin parish” does not put Clondalkin inside itself.
  def not_own(words) = [ @story.place_name, *@story.other_names ].compact_blank.reduce(modern(words)) { |text, name| text.gsub(/\b#{Regexp.escape(name)}\b/i, " ") }

  # A county lies in itself: Logainm gives a county no county.
  def county_of(place) = place.category == "county" ? place.name : place.county

  # Logainm puts the place inside one whose name the book's words contain.
  def inside?(place, words)
    words = not_own(words)
    [ place.county, *place.containers.map { |container| container["name"] } ].compact.any? { |name| TextMatch.words_in?(name, words) }
  end

  def modern(words) = OLD_COUNTIES.reduce(words.to_s) { |text, (old, now)| text.gsub(old, now) }

  # Units of one place: all in one county, each within SAME_PLACE_KM of the
  # others, or, if it has no point, containing one of them. A county's point is
  # its middle, far from its namesake town, so a county too must contain one.
  def one_place?(places)
    located = places.select { |place| place.located? && place.category != "county" }
    return false if located.empty? || places.map { |place| county_of(place) }.uniq.size > 1

    places.all? do |place|
      if located.include?(place)
        located.all? { |other| place.kilometres_to(other) <= SAME_PLACE_KM }
      else
        located.any? { |other| other.containers.include?({ "name" => place.name, "category" => place.category }) }
      end
    end
  end

  def describe(place) = [ place.name, place.category, place.county ].compact.join(", ")

  def none(rule, reason) = { rule:, reason:, considered: @considered || [] }
end

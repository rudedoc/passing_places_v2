# Step 6 of 7. Chooses one of a story's candidate places, or none. Each rule
# narrows the candidates, in this order, and every candidate it drops is saved
# with the reason:
#
#   within     keep those that Logainm puts inside the larger place the book
#              names for the story ("near Killarney", "Co. Kerry").
#   book area  otherwise keep those in the counties the book is about. If the
#              book has counties and no candidate is in them, choose none.
#   type       keep those whose Logainm category is the kind of place the book
#              says it is (a castle, a lake), if any are.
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
class ChoosePlace
  VERSION = "choose-v3"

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

  STREETS = [ "street", "road" ].freeze
  MODERN_AREAS = [ "electoral division", "municipal district", "borough district" ].freeze
  UNITS = [ [ "population centre", "town", "village", "city", "locality" ], [ "civil parish" ], [ "townland", "sub-townland" ] ].freeze
  SAME_PLACE_KM = 5

  NOTHING_TO_CHOOSE = {
    "no_name" => "The story names no place.",
    "name_not_in_text" => "The place name is not in the book, so it was not looked up.",
    "not_found" => "Logainm has no place by that name."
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

    places = @lookup.candidates.to_a
    @considered = places.map { |place| { "logainm_id" => place.logainm_id, "name" => place.name, "category" => place.category, "county" => place.county } }
    rules = []

    if @story.within.present? && @story.within_found
      inside = places.select { |place| inside?(place, @story.within) }
      places, rules = narrow(places, inside, rules, "within", "not inside “#{@story.within}”") if inside.any?
    end

    if rules.exclude?("within") && @book.counties.any?
      in_area = places.select { |place| @book.counties.include?(place.county) }
      places, rules = narrow(places, in_area, rules, "book_area", "not in #{@book.counties.to_sentence(two_words_connector: ' or ', last_word_connector: ' or ')}")
      return none("outside_book_area", "No candidate lies in the counties the book is about.") if places.empty?
    end

    categories = TYPE_CATEGORIES[@story.place_type]
    if categories && places.size > 1
      typed = places.select { |place| categories.include?(place.category) }
      places, rules = narrow(places, typed, rules, "type", "not a #{@story.place_type}") if typed.any?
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
    { logainm_id: chosen.logainm_id, rule: rules.any? ? rules.join("+") : "only_candidate", considered: @considered,
      reason: "Chose #{describe(chosen)}: #{rules.any? ? "the one candidate left after #{rules.join(', then ')}" : 'the only candidate'}." }
  end

  def narrow(places, kept, rules, rule, why)
    dropped = places - kept
    return [ places, rules ] if dropped.empty?

    dropped.each { |place| @considered.find { |entry| entry["logainm_id"] == place.logainm_id }.merge!("dropped_by" => rule, "why" => why) }
    [ kept, rules + [ rule ] ]
  end

  # Logainm puts the place inside one whose name the book's words contain.
  def inside?(place, words)
    [ place.county, *place.containers.map { |container| container["name"] } ].compact.any? { |name| TextMatch.words_in?(name, words) }
  end

  # Units of one place: all in one county, each within SAME_PLACE_KM of the
  # others, or, if it has no point, containing one of them.
  def one_place?(places)
    located = places.select(&:located?)
    return false if located.empty? || places.map(&:county).uniq.size > 1

    places.all? do |place|
      if place.located?
        located.all? { |other| kilometres(place, other) <= SAME_PLACE_KM }
      else
        located.any? { |other| other.containers.include?({ "name" => place.name, "category" => place.category }) }
      end
    end
  end

  def kilometres(one, other)
    north = (one.latitude - other.latitude).to_f
    east = (one.longitude - other.longitude).to_f * Math.cos((one.latitude + other.latitude).to_f / 2 * Math::PI / 180)
    Math.sqrt(north**2 + east**2) * 111.2
  end

  def describe(place) = [ place.name, place.category, place.county ].compact.join(", ")

  def none(rule, reason) = { rule:, reason:, considered: @considered || [] }
end

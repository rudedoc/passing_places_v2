# Step 7 of 9. Puts a story on the map at its chosen place, and no more
# precisely than that place is: a castle is a site, a townland a townland, a
# street a street, a town a settlement, a city a city (its circle four times a
# town's: Logainm's point for Dublin is by the docks, 2.9 km from Dublin Castle).
# A county or a river gets no point, because one point would claim more than is
# known. Neither does a place Logainm holds no point for. A street, townland,
# site or feature whose point Logainm extrapolated has a stand-in, shared with the
# other places of its city or parish (44 Dublin streets share one point;
# Cullenswood, Portobello and Milltown another), so it gets the circle of its
# city, if Logainm puts it in one, else of a parish. A street whose name is no
# street's (Santry Court, Crinken) is mostly a modern one, named after a house or
# place that stood near: it gets a feature's circle, not a street's.
class PinPlace
  VERSION = "pin-v6"

  PRECISION = {
    "site" => [ "castle", "monument", "ecclesiastical site", "house", "bridge", "well", "tomb", "cairn", "enclosure",
                "graveyard, cemetery, burial ground", "cave(s), souterrain(s)", "ford", "crossroads", "quay, pier, wharf",
                "landing-place", "waterfall", "man-made feature", "minor feature", "rock or rocks", "harbour", "field" ],
    "street" => [ "street", "road" ],
    "townland" => [ "townland", "sub-townland" ],
    "settlement" => [ "town", "village", "population centre", "locality" ],
    "city" => [ "city" ],
    "parish" => [ "civil parish", "electoral division" ],
    "barony" => [ "barony", "municipal district" ],
    "county" => [ "county", "administrative county", "province", "diocese" ],
    "line" => [ "river", "canal" ]
  }.freeze
  NOT_PINNED = %w[county line].freeze
  STAND_IN = %w[street townland site feature].freeze

  def self.call(choice) = new(choice).call

  # Natural features (lakes, mountains, islands, bays) and anything unlisted.
  def self.precision_of(category) = PRECISION.find { |_, categories| categories.include?(category) }&.first || "feature"

  # A street named after a place is pinned as that place: a feature.
  def self.precision_for(place)
    precision = precision_of(place&.category)
    precision == "street" && !Place.street_name?(place.name) ? "feature" : precision
  end

  def initialize(choice)
    @choice = choice
  end

  def call
    Pin.where(choice: @choice).delete_all
    Pin.create!(choice: @choice, pin_version: VERSION, **decide)
  end

  private

  def decide
    place = @choice.place
    return { precision: "none", reason: "No place was chosen (#{@choice.rule})." } unless place

    precision = self.class.precision_for(place)
    if NOT_PINNED.include?(precision)
      return { precision:, reason: "#{place.name} is a #{place.category}: one point would claim more than is known." }
    end
    return { precision:, reason: "Logainm holds no point in Ireland for #{place.name}." } unless place.located?

    approximate = place.accurate == false
    if approximate && place.raw.dig("geography", "source") == "extrapolation" && STAND_IN.include?(precision)
      wider = place.containers.any? { |container| container["category"] == "city" } ? "city" : "parish"
      return { precision: wider, latitude: place.latitude, longitude: place.longitude, approximate:,
               reason: "In a #{wider}'s circle around #{place.name} (#{place.category}): Logainm's point for it is extrapolated, a stand-in shared with other places of its #{wider}." }
    end
    named_after = (" named after a place: its name is no street's" if precision != self.class.precision_of(place.category))
    { precision:, latitude: place.latitude, longitude: place.longitude, approximate:,
      reason: "At #{place.name} (#{place.category}#{named_after}), as a #{precision}#{'; Logainm marks its point as approximate' if approximate}." }
  end
end

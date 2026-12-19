# Step 7 of 9. Puts a story on the map at its chosen place, and no more
# precisely than that place is: a castle is a site, a townland a townland, a
# street a street, a town a settlement, a city a city (its circle four times a
# town's: Logainm's point for Dublin is by the docks, 2.9 km from Dublin Castle).
# A county or a river gets no point, because one point would claim more than is
# known. Neither does a place Logainm holds no point for. A street whose point
# Logainm marks as approximate gets a city's circle: Logainm gives such a street
# the point of its city or town (44 Dublin streets share one point).
class PinPlace
  VERSION = "pin-v4"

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

  def self.call(choice) = new(choice).call

  # Natural features (lakes, mountains, islands, bays) and anything unlisted.
  def self.precision_of(category) = PRECISION.find { |_, categories| categories.include?(category) }&.first || "feature"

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

    precision = self.class.precision_of(place.category)
    if NOT_PINNED.include?(precision)
      return { precision:, reason: "#{place.name} is a #{place.category}: one point would claim more than is known." }
    end
    return { precision:, reason: "Logainm holds no point in Ireland for #{place.name}." } unless place.located?

    approximate = place.accurate == false
    if approximate && precision == "street"
      return { precision: "city", latitude: place.latitude, longitude: place.longitude, approximate:,
               reason: "In a city's circle around #{place.name} (#{place.category}): Logainm marks the street's point as approximate, and gives such a street the point of its city or town." }
    end
    { precision:, latitude: place.latitude, longitude: place.longitude, approximate:,
      reason: "At #{place.name} (#{place.category}), as a #{precision}#{'; Logainm marks its point as approximate' if approximate}." }
  end
end

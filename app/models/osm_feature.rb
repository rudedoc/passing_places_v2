# A landmark from OpenStreetMap (© OpenStreetMap contributors, ODbL): a castle, church,
# graveyard, bridge, cross or other feature a story may name, or ("named:") a building or
# street found only by its name or an old one. Each in its county. Loaded by LoadOsm.
# Also ("place:") a town, village or suburb with an old name, kept only for that name
# (Kingstown, now Dún Laoghaire): never a landmark.
class OsmFeature < ApplicationRecord
  include Located
  include FoundByName

  scope :landmarks, -> { where.not("kind LIKE 'place:%'") }
  scope :towns, -> { where("kind LIKE 'place:%'") }

  # What is searched for a name: the name, and the other names among the tags.
  def self.name_text = "coalesce(name, '') || ' ' || tags::text"

  def names = LandmarkName.names(name, tags)

  # Heritage-listed, historic, or under an old name. A ruin with a name is not enough: a house
  # called Delville in Lucan is not Delany's, in Glasnevin, long gone.
  def old? = tags.keys.any? { |key| key.match?(/\A(historic|heritage|old_name|ref:IE:(smr|niah))/) }

  # A shop, pub, café or restaurant in only by its name: as likely today's trade as the place a
  # book means ("Crows Nest", a barber's, is not the Dublin Society's house in Crow Street).
  def trade? = kind.start_with?("named:") && (tags.key?("shop") || tags["amenity"].in?(%w[pub bar cafe restaurant fast_food]))

  # A post box, car park, bike or taxi stand, charging point or the like, named for the street it
  # stands on: it marks a stretch of the street, never a building a book means (FindLandmark).
  FIXTURES = %w[post_box parking parking_entrance bicycle_parking bicycle_rental motorcycle_parking taxi charging_station
                recycling atm telephone car_sharing bench waste_basket vending_machine].freeze
  def fixture? = tags["amenity"].in?(FIXTURES)

  # "Maryborough;Maryboro'" is two old names; old_name:source is none.
  def old_names = tags.select { |key, _| key.start_with?("old_name") && !key.match?(/source|note|wiki/) }.values.flat_map { |value| value.split(";").map(&:strip) }

  def url = "https://www.openstreetmap.org/#{osm_type}/#{osm_id}"
end

# A landmark from OpenStreetMap (© OpenStreetMap contributors, ODbL): a castle, church,
# graveyard, bridge, cross or other feature a story may name, or ("named:") a building or
# street found only by its name or an old one. Each in its county. Loaded by LoadOsm.
class OsmFeature < ApplicationRecord
  include Located
  include FoundByName

  # What is searched for a name: the name, and the other names among the tags.
  def self.name_text = "coalesce(name, '') || ' ' || tags::text"

  def names = LandmarkName.names(name, tags)

  # Heritage-listed, historic, or under an old name. A ruin with a name is not enough: a house
  # called Delville in Lucan is not Delany's, in Glasnevin, long gone.
  def old? = tags.keys.any? { |key| key.match?(/\A(historic|heritage|old_name|ref:IE:(smr|niah))/) }

  def url = "https://www.openstreetmap.org/#{osm_type}/#{osm_id}"
end

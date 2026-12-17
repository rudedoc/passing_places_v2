# A landmark from OpenStreetMap (© OpenStreetMap contributors, ODbL): a castle, church,
# graveyard, bridge, cross or other feature a story may name. Loaded by LoadOsm.
class OsmFeature < ApplicationRecord
  include Located

  def url = "https://www.openstreetmap.org/#{osm_type}/#{osm_id}"
end

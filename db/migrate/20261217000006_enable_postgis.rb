# PostGIS: distances on the earth's surface (ST_DWithin), and osm2pgsql, which needs it to
# load OpenStreetMap into this database. Positions stay plain latitude and longitude columns,
# which schema.rb can describe; each landmark table gets a spatial index on their point.
class EnablePostgis < ActiveRecord::Migration[8.1]
  POINT = "geography(ST_SetSRID(ST_MakePoint(longitude::float8, latitude::float8), 4326))".freeze

  def change
    enable_extension "postgis"
    remove_index :monuments, %i[latitude longitude]
    remove_index :osm_features, %i[latitude longitude]
    add_index :monuments, POINT, using: :gist, name: "monuments_point"
    add_index :osm_features, POINT, using: :gist, name: "osm_features_point"
  end
end

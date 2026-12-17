# Ireland's OpenStreetMap landmarks (© OpenStreetMap contributors, ODbL): what a story may
# name inside a place, at its point or the centre of its shape. Filled by LoadOsm.
class CreateOsmFeatures < ActiveRecord::Migration[8.1]
  def change
    create_table :osm_features do |t|
      t.string :osm_type, null: false
      t.bigint :osm_id, null: false
      t.string :kind, null: false # historic:castle, worship, burial, bridge... (config/osm_features.lua)
      t.string :name
      t.string :name_ga
      t.decimal :latitude, precision: 9, scale: 6, null: false
      t.decimal :longitude, precision: 9, scale: 6, null: false
      t.jsonb :tags, null: false, default: {}
      t.index %i[osm_type osm_id], unique: true
      t.index %i[latitude longitude]
      t.index :kind
      t.check_constraint "osm_type IN ('node', 'way', 'relation')", name: "osm_features_type"
    end
  end
end

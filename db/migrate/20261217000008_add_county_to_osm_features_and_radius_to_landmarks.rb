class AddCountyToOsmFeaturesAndRadiusToLandmarks < ActiveRecord::Migration[8.1]
  def change
    # The county each feature lies in, from OpenStreetMap's county boundaries (joined to
    # Logainm by its id), as Logainm names it: "Dublin".
    add_column :osm_features, :county, :string
    add_index :osm_features, :county

    # How far the story may lie from a landmark's point: 0 for a building, more for a street.
    add_column :landmarks, :radius, :integer, default: 0, null: false
  end
end

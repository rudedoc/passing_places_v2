# FindLandmark's result for each pin: the landmark the book names inside the pinned place,
# or why there is none.
class CreateLandmarks < ActiveRecord::Migration[8.1]
  def change
    create_table :landmarks do |t|
      t.references :pin, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :outcome, null: false # found, several, none, unnamed or skipped
      t.string :kind # castle, abbey, church, churchyard, bridge, well, cross, round tower, gate
      t.text :words # the book's words looked at
      t.string :rule # named or only_one, when found
      t.string :name
      t.string :source # smr or osm: whose point it is
      t.string :ref # the SMR number, or the OpenStreetMap object
      t.string :url
      t.decimal :latitude, precision: 9, scale: 6
      t.decimal :longitude, precision: 9, scale: 6
      t.integer :metres # from the pin
      t.jsonb :considered, null: false, default: []
      t.text :reason, null: false
      t.string :landmark_version, null: false
      t.timestamps
      t.check_constraint "outcome IN ('found', 'several', 'none', 'unnamed', 'skipped')", name: "landmarks_outcome"
    end
  end
end

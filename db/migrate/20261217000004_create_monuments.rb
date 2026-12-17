# The National Monuments Service's open data (archaeology.ie, CC BY 4.0) in one table:
# the Sites and Monuments Record, the lists drawn from it (holy wells, stone circles,
# sweathouses, rock art, Monuments to Visit), the Wreck Inventory and the World Heritage
# properties. The columns are what the datasets share; raw keeps each source row whole.
class CreateMonuments < ActiveRecord::Migration[8.1]
  def change
    create_table :monuments do |t|
      t.string :source, null: false # smr, wreck or world_heritage
      t.string :ref, null: false # the SMR number, the wreck number or the UNESCO id
      t.string :name # from Monuments to Visit, a wreck or a World Heritage property: SMR records have none
      t.string :kind, null: false # the monument class, or the wreck's classification
      t.string :county
      t.string :townland
      t.string :locality # Monuments to Visit's locality, or where a wreck was lost
      t.decimal :latitude, precision: 9, scale: 6 # none when the record is unlocated
      t.decimal :longitude, precision: 9, scale: 6
      t.integer :year # the year a wreck was lost
      t.text :notes
      t.text :citations
      t.string :url
      t.string :lists, array: true, null: false, default: []
      t.jsonb :raw, null: false, default: {}
      t.timestamps
      t.index %i[source ref], unique: true
      t.index %i[latitude longitude]
      t.check_constraint "source IN ('smr', 'wreck', 'world_heritage')", name: "monuments_source"
    end
  end
end

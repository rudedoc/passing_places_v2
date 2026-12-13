# MeasureBook's output: how clean a book's loaded text is and how many places it
# names. Its verdict gates extraction.
class CreateMeasurements < ActiveRecord::Migration[8.1]
  def change
    create_table :measurements do |t|
      t.references :book, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :text_sha256, null: false
      t.jsonb :metrics, null: false, default: {}
      t.jsonb :evidence, null: false, default: {}
      t.boolean :passed, null: false
      t.string :failures, array: true, null: false, default: []
      t.string :measure_version, null: false
      t.timestamps
    end
  end
end

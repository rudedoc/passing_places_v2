# A person's answers for one story: is it a story, and where does it happen?
# Only these answers count when the steps are scored.
class CreateChecks < ActiveRecord::Migration[8.1]
  def change
    create_table :checks do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.boolean :is_story, null: false
      t.string :place_answer
      t.integer :logainm_id
      t.text :place_note
      t.string :precision
      t.text :note
      t.timestamps
    end
    add_foreign_key :checks, :places, column: :logainm_id, primary_key: :logainm_id
    add_check_constraint :checks, "place_answer IN ('logainm', 'not_in_logainm', 'nowhere', 'unsure')", name: "checks_place_answer"
    add_check_constraint :checks, "(place_answer = 'logainm') = (logainm_id IS NOT NULL)", name: "checks_logainm_id"
    add_check_constraint :checks, "precision IN ('site', 'townland', 'settlement', 'parish', 'barony', 'county')", name: "checks_precision"
  end
end

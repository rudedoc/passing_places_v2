# The hand-check is gone (16 December): the steps keep only what they are sure
# of, and nothing is checked by hand. The answers were exported to
# tmp/checks-2026-12-16.json before the drop.
class DropChecks < ActiveRecord::Migration[8.1]
  def change
    drop_table :checks do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.boolean :is_story, null: false
      t.string :place_answer
      t.integer :logainm_id
      t.text :place_note
      t.string :precision
      t.text :note
      t.timestamps
      t.string :answered_by, null: false, default: "person"
      t.integer :holder_logainm_id
      t.foreign_key :places, column: :logainm_id, primary_key: :logainm_id
      t.check_constraint "(place_answer = 'logainm') = (logainm_id IS NOT NULL)", name: "checks_logainm_id"
      t.check_constraint "precision IN ('site', 'street', 'townland', 'settlement', 'parish', 'barony', 'county')", name: "checks_precision"
      t.check_constraint "answered_by IN ('person', 'claude')", name: "checks_answered_by"
      t.check_constraint "holder_logainm_id IS NULL OR place_answer = 'not_in_logainm'", name: "checks_holder_logainm_id"
      t.check_constraint "place_answer IN ('logainm', 'not_in_logainm', 'abroad', 'nowhere', 'unsure')", name: "checks_place_answer"
    end
  end
end

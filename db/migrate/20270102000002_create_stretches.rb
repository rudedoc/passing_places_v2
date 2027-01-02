# Step 12's output: which of a passage's sentences the phone reads aloud of a story, or why it
# keeps to those around the quote.
class CreateStretches < ActiveRecord::Migration[8.1]
  def change
    create_table :stretches do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :llm_call, foreign_key: true
      t.string :outcome, null: false
      t.integer :first_sentence, comment: "counted from 1 in the passage"
      t.integer :last_sentence
      t.integer :starts_at, comment: "where it runs in the passage's characters"
      t.integer :ends_at, comment: "the character after its last"
      t.integer :words
      t.boolean :named, comment: "whom and what it is about is clear from it alone"
      t.jsonb :faults, null: false, default: [], comment: "what the checks found in the model's choices, and it was asked again"
      t.text :reason, null: false
      t.string :stretch_version, null: false
      t.timestamps
      t.check_constraint "outcome IN ('chosen', 'failed', 'skipped')", name: "stretches_outcome"
    end
  end
end

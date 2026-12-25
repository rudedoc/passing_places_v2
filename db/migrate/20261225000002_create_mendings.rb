# Step 11's output: the book's sentences the phone would say of a story, with what the
# scanner misread corrected; each correction the model proposed, made or refused and why;
# the words it kept as the author's; and the words still unknown. One row per story.
class CreateMendings < ActiveRecord::Migration[8.1]
  def change
    create_table :mendings do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :llm_call, foreign_key: true
      t.string :outcome, null: false
      t.text :original
      t.text :text
      t.jsonb :fixes, null: false, default: []
      t.jsonb :kept, null: false, default: []
      t.jsonb :unknown, null: false, default: []
      t.text :reason, null: false
      t.string :mend_version, null: false
      t.timestamps
    end
    add_check_constraint :mendings, "outcome IN ('mended', 'unchanged', 'failed', 'skipped')", name: "mendings_outcome"
  end
end

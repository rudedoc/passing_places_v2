# Step 13's output: the voice's reading of what the phone says of a story, or why there is none.
class CreateRecordings < ActiveRecord::Migration[8.1]
  def change
    create_table :recordings do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :outcome, null: false
      t.string :sha, comment: "of the voice, the model and the script: the file's name"
      t.text :script, comment: "what the voice was given to read"
      t.string :voice
      t.string :model
      t.float :seconds
      t.integer :bytes
      t.integer :credits, null: false, default: 0
      t.text :reason, null: false
      t.string :record_version, null: false
      t.timestamps
      t.index :sha
      t.check_constraint "outcome IN ('recorded', 'failed', 'skipped')", name: "recordings_outcome"
    end
  end
end

# Step 10's output: how worth telling the model judged each story the phone can say, as one
# of five bands with why; or why there is no band. One row per story.
class CreateRatings < ActiveRecord::Migration[8.1]
  def change
    create_table :ratings do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :llm_call, foreign_key: true
      t.integer :band
      t.text :reason, null: false
      t.string :outcome, null: false
      t.string :rate_version, null: false
      t.timestamps
    end
    add_check_constraint :ratings, "outcome IN ('rated', 'failed', 'skipped')", name: "ratings_outcome"
    add_check_constraint :ratings, "band BETWEEN 1 AND 5", name: "ratings_band"
  end
end

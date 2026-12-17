# A person's thumbs up or down on where a placed story was put (17 December).
# The steps never read it. It keeps the place and precision it judged, so when
# a re-run moves the story the mark shows as out of date.
class CreateReviews < ActiveRecord::Migration[8.1]
  def change
    create_table :reviews do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :verdict, null: false
      t.integer :logainm_id, null: false
      t.string :precision, null: false
      t.timestamps
      t.check_constraint "verdict IN ('up', 'down')", name: "reviews_verdict"
    end
  end
end

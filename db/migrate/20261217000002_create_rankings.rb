# find-v2 and rank-v1. FindBooks now only keeps a hit, or turns it away by its
# catalogue record; RankBooks has the model order the kept books and shortlists
# the best whose text can be downloaded, so the text checks move with it.
class CreateRankings < ActiveRecord::Migration[8.1]
  def change
    reversible { |direction| direction.up { execute "DELETE FROM candidates" } } # bin/rails books:find makes them again
    remove_check_constraint :candidates, "outcome IN ('shortlisted', 'ranked', 'turned_away', 'failed')", name: "candidates_outcome"
    add_check_constraint :candidates, "outcome IN ('kept', 'turned_away')", name: "candidates_outcome"
    remove_column :candidates, :text_url, :string
    remove_column :candidates, :text_bytes, :bigint

    create_table :rankings do |t|
      t.references :candidate, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :llm_call, foreign_key: true
      t.string :target, null: false
      t.boolean :relevant
      t.string :relevance
      t.string :work_type
      t.string :place_yield
      t.text :note
      t.integer :rank, null: false
      t.string :outcome, null: false
      t.text :reason, null: false
      t.string :text_url
      t.bigint :text_bytes
      t.string :rank_version, null: false
      t.timestamps
      t.index %i[target rank]
      t.check_constraint "outcome IN ('shortlisted', 'ranked', 'turned_away', 'failed')", name: "rankings_outcome"
    end
  end
end

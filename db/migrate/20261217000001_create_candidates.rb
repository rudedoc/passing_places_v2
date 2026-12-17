# FindBooks (find-v1): every book a search for a target turned up, ranked by its
# catalogue record: shortlisted, ranked below the shortlist, or turned away and why.
class CreateCandidates < ActiveRecord::Migration[8.1]
  def change
    create_table :candidates do |t|
      t.string :target, null: false
      t.string :provider, null: false
      t.string :identifier, null: false
      t.string :title, null: false
      t.string :author
      t.integer :year
      t.string :volume
      t.string :subjects, array: true, default: [], null: false
      t.string :found_by, array: true, default: [], null: false
      t.integer :downloads
      t.integer :score, null: false
      t.string :score_reasons, array: true, default: [], null: false
      t.integer :rank, null: false
      t.string :outcome, null: false
      t.text :reason, null: false
      t.string :text_url
      t.bigint :text_bytes
      t.string :source_url, null: false
      t.string :find_version, null: false
      t.timestamps
      t.index %i[target provider identifier], unique: true
      t.check_constraint "outcome IN ('shortlisted', 'ranked', 'turned_away', 'failed')", name: "candidates_outcome"
    end
  end
end

# DescribePlace (describe-v1): what Wikidata says about a chosen Logainm place,
# joined by its Logainm id. Context for telling a story, never evidence of where.
class CreateWikidataEntries < ActiveRecord::Migration[8.1]
  def change
    create_table :wikidata_entries do |t|
      t.integer :logainm_id, null: false, index: { unique: true }
      t.string :status, null: false
      t.text :reason, null: false
      t.string :wikidata_id
      t.string :label
      t.text :description
      t.string :name_ga
      t.string :kinds, array: true, default: [], null: false
      t.string :inception
      t.string :image
      t.string :wikipedia_url
      t.integer :sitelinks
      t.integer :entry_count
      t.jsonb :raw, default: [], null: false
      t.string :describe_version, null: false
      t.timestamps
    end
  end
end

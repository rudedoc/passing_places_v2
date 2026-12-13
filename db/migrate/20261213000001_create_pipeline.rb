# One table per pipeline step. Each row points at the row it was made from, and
# deleting an input deletes everything made from it, so no output outlives its
# source.
#
#   books → passages → extractions → stories → lookups → choices → pins
#
# places and place_searches are the Logainm cache; llm_calls records every model call.
class CreatePipeline < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |t|
      t.string :provider, null: false
      t.string :provider_id, null: false
      t.string :slug, null: false
      t.string :title, null: false
      t.string :author
      t.integer :published_year
      t.string :source_url
      t.string :rights_status, null: false
      t.string :counties, array: true, null: false, default: []
      t.text :original_text, null: false
      t.string :original_sha256, null: false
      t.text :text
      t.string :load_version
      t.timestamps
    end
    add_index :books, [ :provider, :provider_id ], unique: true
    add_index :books, :slug, unique: true
    add_check_constraint :books, "rights_status IN ('public_release', 'internal_research', 'blocked')", name: "books_rights_status"

    create_table :passages do |t|
      t.references :book, null: false, foreign_key: { on_delete: :cascade }
      t.integer :position, null: false
      t.string :chapter
      t.string :kind, null: false
      t.text :text, null: false
      t.integer :start_offset, null: false
      t.integer :end_offset, null: false
      t.string :split_version, null: false
      t.timestamps
    end
    add_index :passages, [ :book_id, :position ], unique: true
    add_check_constraint :passages, "kind IN ('prose', 'list')", name: "passages_kind"

    create_table :llm_calls do |t|
      t.string :purpose, null: false
      t.string :model, null: false
      t.string :provider
      t.references :subject, polymorphic: true
      t.jsonb :request, null: false
      t.jsonb :response
      t.text :error
      t.integer :input_tokens, null: false, default: 0
      t.integer :output_tokens, null: false, default: 0
      t.integer :cost_micros, null: false, default: 0
      t.float :seconds
      t.timestamps
    end

    create_table :extractions do |t|
      t.references :passage, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.references :llm_call, foreign_key: true
      t.string :status, null: false
      t.text :error
      t.string :extract_version, null: false
      t.timestamps
    end
    add_check_constraint :extractions, "status IN ('read', 'failed')", name: "extractions_status"

    create_table :stories do |t|
      t.references :extraction, null: false, foreign_key: { on_delete: :cascade }
      t.references :book, null: false, foreign_key: { on_delete: :cascade }
      t.integer :position, null: false
      t.string :title, null: false
      t.text :summary
      t.text :quote, null: false
      t.boolean :quote_found, null: false
      t.string :place_name
      t.boolean :place_name_found, null: false, default: false
      t.text :place_words
      t.boolean :place_words_found, null: false, default: false
      t.string :place_type
      t.string :within
      t.boolean :within_found, null: false, default: false
      t.timestamps
    end
    add_index :stories, [ :extraction_id, :position ], unique: true

    create_table :places do |t|
      t.integer :logainm_id, null: false
      t.string :name_en
      t.string :name_ga
      t.string :category, null: false
      t.string :county
      t.decimal :latitude, precision: 9, scale: 6
      t.decimal :longitude, precision: 9, scale: 6
      t.boolean :accurate
      t.jsonb :raw, null: false, default: {}
      t.datetime :retrieved_at, null: false
      t.timestamps
    end
    add_index :places, :logainm_id, unique: true

    create_table :place_searches do |t|
      t.string :query, null: false
      t.integer :logainm_ids, array: true, null: false, default: []
      t.integer :total_count, null: false
      t.datetime :retrieved_at, null: false
      t.timestamps
    end
    add_index :place_searches, :query, unique: true

    create_table :lookups do |t|
      t.references :story, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :status, null: false
      t.jsonb :queries, null: false, default: []
      t.integer :logainm_ids, array: true, null: false, default: []
      t.string :lookup_version, null: false
      t.timestamps
    end
    add_check_constraint :lookups, "status IN ('found', 'not_found', 'no_name', 'name_not_in_text')", name: "lookups_status"

    create_table :choices do |t|
      t.references :lookup, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.integer :logainm_id
      t.string :rule, null: false
      t.text :reason, null: false
      t.jsonb :considered, null: false, default: []
      t.string :choose_version, null: false
      t.timestamps
    end
    add_foreign_key :choices, :places, column: :logainm_id, primary_key: :logainm_id

    create_table :pins do |t|
      t.references :choice, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :precision, null: false
      t.decimal :latitude, precision: 9, scale: 6
      t.decimal :longitude, precision: 9, scale: 6
      t.boolean :approximate, null: false, default: false
      t.text :reason, null: false
      t.string :pin_version, null: false
      t.timestamps
    end
  end
end

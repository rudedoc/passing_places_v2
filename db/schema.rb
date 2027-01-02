# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2027_01_02_000002) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "postgis"

  create_table "books", force: :cascade do |t|
    t.string "provider", null: false
    t.string "provider_id", null: false
    t.string "slug", null: false
    t.string "title", null: false
    t.string "author"
    t.integer "published_year"
    t.string "source_url"
    t.string "rights_status", null: false
    t.string "counties", default: [], null: false, array: true
    t.text "original_text", null: false
    t.string "original_sha256", null: false
    t.text "text"
    t.string "load_version"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "load_report", default: {}, null: false
    t.text "read_despite_gate"
    t.index ["provider", "provider_id"], name: "index_books_on_provider_and_provider_id", unique: true
    t.index ["slug"], name: "index_books_on_slug", unique: true
    t.check_constraint "rights_status::text = ANY (ARRAY['public_release'::character varying, 'internal_research'::character varying, 'blocked'::character varying]::text[])", name: "books_rights_status"
  end

  create_table "candidates", force: :cascade do |t|
    t.string "target", null: false
    t.string "provider", null: false
    t.string "identifier", null: false
    t.string "title", null: false
    t.string "author"
    t.integer "year"
    t.string "volume"
    t.string "subjects", default: [], null: false, array: true
    t.string "found_by", default: [], null: false, array: true
    t.integer "downloads"
    t.integer "score", null: false
    t.string "score_reasons", default: [], null: false, array: true
    t.integer "rank", null: false
    t.string "outcome", null: false
    t.text "reason", null: false
    t.string "source_url", null: false
    t.string "find_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["target", "provider", "identifier"], name: "index_candidates_on_target_and_provider_and_identifier", unique: true
    t.check_constraint "outcome::text = ANY (ARRAY['kept'::character varying, 'turned_away'::character varying]::text[])", name: "candidates_outcome"
  end

  create_table "choices", force: :cascade do |t|
    t.bigint "lookup_id", null: false
    t.integer "logainm_id"
    t.string "rule", null: false
    t.text "reason", null: false
    t.jsonb "considered", default: [], null: false
    t.string "choose_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lookup_id"], name: "index_choices_on_lookup_id", unique: true
  end

  create_table "extractions", force: :cascade do |t|
    t.bigint "passage_id", null: false
    t.bigint "llm_call_id"
    t.string "status", null: false
    t.text "error"
    t.string "extract_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["llm_call_id"], name: "index_extractions_on_llm_call_id"
    t.index ["passage_id"], name: "index_extractions_on_passage_id", unique: true
    t.check_constraint "status::text = ANY (ARRAY['read'::character varying, 'failed'::character varying]::text[])", name: "extractions_status"
  end

  create_table "journeys", force: :cascade do |t|
    t.string "client_id", null: false
    t.datetime "started_at", null: false
    t.integer "story_ids", default: [], null: false, array: true
    t.integer "last_sequence", default: 0, null: false
    t.datetime "quiet_until"
    t.datetime "finished_at"
    t.string "finish_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_journeys_on_client_id", unique: true
  end

  create_table "landmarks", force: :cascade do |t|
    t.bigint "pin_id", null: false
    t.string "outcome", null: false
    t.string "kind"
    t.text "words"
    t.string "rule"
    t.string "name"
    t.string "source"
    t.string "ref"
    t.string "url"
    t.decimal "latitude", precision: 9, scale: 6
    t.decimal "longitude", precision: 9, scale: 6
    t.integer "metres"
    t.jsonb "considered", default: [], null: false
    t.text "reason", null: false
    t.string "landmark_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "radius", default: 0, null: false
    t.index ["pin_id"], name: "index_landmarks_on_pin_id", unique: true
    t.check_constraint "outcome::text = ANY (ARRAY['found'::character varying, 'several'::character varying, 'none'::character varying, 'unnamed'::character varying, 'skipped'::character varying]::text[])", name: "landmarks_outcome"
  end

  create_table "llm_calls", force: :cascade do |t|
    t.string "purpose", null: false
    t.string "model", null: false
    t.string "provider"
    t.string "subject_type"
    t.bigint "subject_id"
    t.jsonb "request", null: false
    t.jsonb "response"
    t.text "error"
    t.integer "input_tokens", default: 0, null: false
    t.integer "output_tokens", default: 0, null: false
    t.integer "cost_micros", default: 0, null: false
    t.float "seconds"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["subject_type", "subject_id"], name: "index_llm_calls_on_subject"
  end

  create_table "lookups", force: :cascade do |t|
    t.bigint "story_id", null: false
    t.string "status", null: false
    t.jsonb "queries", default: [], null: false
    t.integer "logainm_ids", default: [], null: false, array: true
    t.string "lookup_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["story_id"], name: "index_lookups_on_story_id", unique: true
    t.check_constraint "status::text = ANY (ARRAY['found'::character varying, 'not_found'::character varying, 'no_name'::character varying, 'name_not_in_text'::character varying, 'in_index'::character varying, 'in_register'::character varying]::text[])", name: "lookups_status"
  end

  create_table "measurements", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.string "text_sha256", null: false
    t.jsonb "metrics", default: {}, null: false
    t.jsonb "evidence", default: {}, null: false
    t.boolean "passed", null: false
    t.string "failures", default: [], null: false, array: true
    t.string "measure_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_measurements_on_book_id", unique: true
  end

  create_table "mendings", force: :cascade do |t|
    t.bigint "story_id", null: false
    t.bigint "llm_call_id"
    t.string "outcome", null: false
    t.text "original"
    t.text "text"
    t.jsonb "fixes", default: [], null: false
    t.jsonb "kept", default: [], null: false
    t.jsonb "unknown", default: [], null: false
    t.text "reason", null: false
    t.string "mend_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["llm_call_id"], name: "index_mendings_on_llm_call_id"
    t.index ["story_id"], name: "index_mendings_on_story_id", unique: true
    t.check_constraint "outcome::text = ANY (ARRAY['mended'::character varying, 'unchanged'::character varying, 'failed'::character varying, 'skipped'::character varying]::text[])", name: "mendings_outcome"
  end

  create_table "messages", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "monuments", force: :cascade do |t|
    t.string "source", null: false
    t.string "ref", null: false
    t.string "name"
    t.string "kind", null: false
    t.string "county"
    t.string "townland"
    t.string "locality"
    t.decimal "latitude", precision: 9, scale: 6
    t.decimal "longitude", precision: 9, scale: 6
    t.integer "year"
    t.text "notes"
    t.text "citations"
    t.string "url"
    t.string "lists", default: [], null: false, array: true
    t.jsonb "raw", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "geography(st_setsrid(st_makepoint((longitude)::double precision, (latitude)::double precision), 4326))", name: "monuments_point", using: :gist
    t.index ["source", "ref"], name: "index_monuments_on_source_and_ref", unique: true
    t.check_constraint "source::text = ANY (ARRAY['smr'::character varying, 'wreck'::character varying, 'world_heritage'::character varying]::text[])", name: "monuments_source"
  end

  create_table "osm_features", force: :cascade do |t|
    t.string "osm_type", null: false
    t.bigint "osm_id", null: false
    t.string "kind", null: false
    t.string "name"
    t.string "name_ga"
    t.decimal "latitude", precision: 9, scale: 6, null: false
    t.decimal "longitude", precision: 9, scale: 6, null: false
    t.jsonb "tags", default: {}, null: false
    t.string "county"
    t.index "geography(st_setsrid(st_makepoint((longitude)::double precision, (latitude)::double precision), 4326))", name: "osm_features_point", using: :gist
    t.index ["county"], name: "index_osm_features_on_county"
    t.index ["kind"], name: "index_osm_features_on_kind"
    t.index ["osm_type", "osm_id"], name: "index_osm_features_on_osm_type_and_osm_id", unique: true
    t.check_constraint "osm_type::text = ANY (ARRAY['node'::character varying, 'way'::character varying, 'relation'::character varying]::text[])", name: "osm_features_type"
  end

  create_table "passages", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.integer "position", null: false
    t.string "chapter"
    t.string "kind", null: false
    t.text "text", null: false
    t.integer "start_offset", null: false
    t.integer "end_offset", null: false
    t.string "split_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id", "position"], name: "index_passages_on_book_id_and_position", unique: true
    t.index ["book_id"], name: "index_passages_on_book_id"
    t.check_constraint "kind::text = ANY (ARRAY['prose'::character varying, 'list'::character varying]::text[])", name: "passages_kind"
  end

  create_table "pins", force: :cascade do |t|
    t.bigint "choice_id", null: false
    t.string "precision", null: false
    t.decimal "latitude", precision: 9, scale: 6
    t.decimal "longitude", precision: 9, scale: 6
    t.boolean "approximate", default: false, null: false
    t.text "reason", null: false
    t.string "pin_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["choice_id"], name: "index_pins_on_choice_id", unique: true
  end

  create_table "place_searches", force: :cascade do |t|
    t.string "query", null: false
    t.integer "logainm_ids", default: [], null: false, array: true
    t.integer "total_count", null: false
    t.datetime "retrieved_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["query"], name: "index_place_searches_on_query", unique: true
  end

  create_table "places", force: :cascade do |t|
    t.integer "logainm_id", null: false
    t.string "name_en"
    t.string "name_ga"
    t.string "category", null: false
    t.string "county"
    t.decimal "latitude", precision: 9, scale: 6
    t.decimal "longitude", precision: 9, scale: 6
    t.boolean "accurate"
    t.jsonb "raw", default: {}, null: false
    t.datetime "retrieved_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["logainm_id"], name: "index_places_on_logainm_id", unique: true
  end

  create_table "rankings", force: :cascade do |t|
    t.bigint "candidate_id", null: false
    t.bigint "llm_call_id"
    t.string "target", null: false
    t.boolean "relevant"
    t.string "relevance"
    t.string "work_type"
    t.string "place_yield"
    t.text "note"
    t.integer "rank", null: false
    t.string "outcome", null: false
    t.text "reason", null: false
    t.string "text_url"
    t.bigint "text_bytes"
    t.string "rank_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["candidate_id"], name: "index_rankings_on_candidate_id", unique: true
    t.index ["llm_call_id"], name: "index_rankings_on_llm_call_id"
    t.index ["target", "rank"], name: "index_rankings_on_target_and_rank"
    t.check_constraint "outcome::text = ANY (ARRAY['shortlisted'::character varying, 'ranked'::character varying, 'turned_away'::character varying, 'failed'::character varying]::text[])", name: "rankings_outcome"
  end

  create_table "ratings", force: :cascade do |t|
    t.bigint "story_id", null: false
    t.bigint "llm_call_id"
    t.integer "band"
    t.text "reason", null: false
    t.string "outcome", null: false
    t.string "rate_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "bands", default: [], null: false
    t.index ["llm_call_id"], name: "index_ratings_on_llm_call_id"
    t.index ["story_id"], name: "index_ratings_on_story_id", unique: true
    t.check_constraint "band >= 1 AND band <= 5", name: "ratings_band"
    t.check_constraint "outcome::text = ANY (ARRAY['rated'::character varying, 'failed'::character varying, 'skipped'::character varying]::text[])", name: "ratings_outcome"
  end

  create_table "recordings", force: :cascade do |t|
    t.bigint "story_id", null: false
    t.string "outcome", null: false
    t.string "sha", comment: "of the voice, the model and the script: the file's name"
    t.text "script", comment: "what the voice was given to read"
    t.string "voice"
    t.string "model"
    t.float "seconds"
    t.integer "bytes"
    t.integer "credits", default: 0, null: false
    t.text "reason", null: false
    t.string "record_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sha"], name: "index_recordings_on_sha"
    t.index ["story_id"], name: "index_recordings_on_story_id", unique: true
    t.check_constraint "outcome::text = ANY (ARRAY['recorded'::character varying, 'failed'::character varying, 'skipped'::character varying]::text[])", name: "recordings_outcome"
  end

  create_table "reviews", force: :cascade do |t|
    t.bigint "story_id", null: false
    t.string "verdict", null: false
    t.integer "logainm_id", null: false
    t.string "precision", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["story_id"], name: "index_reviews_on_story_id", unique: true
    t.check_constraint "verdict::text = ANY (ARRAY['up'::character varying, 'down'::character varying]::text[])", name: "reviews_verdict"
  end

  create_table "stories", force: :cascade do |t|
    t.bigint "extraction_id", null: false
    t.bigint "book_id", null: false
    t.integer "position", null: false
    t.string "title", null: false
    t.text "summary"
    t.text "quote", null: false
    t.boolean "quote_found", null: false
    t.string "place_name"
    t.boolean "place_name_found", default: false, null: false
    t.text "place_words"
    t.boolean "place_words_found", default: false, null: false
    t.string "place_type"
    t.string "within"
    t.boolean "within_found", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "happened"
    t.string "other_names", default: [], null: false, array: true
    t.index ["book_id"], name: "index_stories_on_book_id"
    t.index ["extraction_id", "position"], name: "index_stories_on_extraction_id_and_position", unique: true
    t.index ["extraction_id"], name: "index_stories_on_extraction_id"
  end

  create_table "stretches", force: :cascade do |t|
    t.bigint "story_id", null: false
    t.bigint "llm_call_id"
    t.string "outcome", null: false
    t.integer "first_sentence", comment: "counted from 1 in the passage"
    t.integer "last_sentence"
    t.integer "starts_at", comment: "where it runs in the passage's characters"
    t.integer "ends_at", comment: "the character after its last"
    t.integer "words"
    t.boolean "named", comment: "whom and what it is about is clear from it alone"
    t.jsonb "faults", default: [], null: false, comment: "what the checks found in the model's choices, and it was asked again"
    t.text "reason", null: false
    t.string "stretch_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["llm_call_id"], name: "index_stretches_on_llm_call_id"
    t.index ["story_id"], name: "index_stretches_on_story_id", unique: true
    t.check_constraint "outcome::text = ANY (ARRAY['chosen'::character varying, 'failed'::character varying, 'skipped'::character varying]::text[])", name: "stretches_outcome"
  end

  create_table "wikidata_entries", force: :cascade do |t|
    t.integer "logainm_id", null: false
    t.string "status", null: false
    t.text "reason", null: false
    t.string "wikidata_id"
    t.string "label"
    t.text "description"
    t.string "name_ga"
    t.string "kinds", default: [], null: false, array: true
    t.string "inception"
    t.string "image"
    t.string "wikipedia_url"
    t.integer "sitelinks"
    t.integer "entry_count"
    t.jsonb "raw", default: [], null: false
    t.string "describe_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["logainm_id"], name: "index_wikidata_entries_on_logainm_id", unique: true
  end

  add_foreign_key "choices", "lookups", on_delete: :cascade
  add_foreign_key "choices", "places", column: "logainm_id", primary_key: "logainm_id"
  add_foreign_key "extractions", "llm_calls"
  add_foreign_key "extractions", "passages", on_delete: :cascade
  add_foreign_key "landmarks", "pins", on_delete: :cascade
  add_foreign_key "lookups", "stories", on_delete: :cascade
  add_foreign_key "measurements", "books", on_delete: :cascade
  add_foreign_key "mendings", "llm_calls"
  add_foreign_key "mendings", "stories", on_delete: :cascade
  add_foreign_key "passages", "books", on_delete: :cascade
  add_foreign_key "pins", "choices", on_delete: :cascade
  add_foreign_key "rankings", "candidates", on_delete: :cascade
  add_foreign_key "rankings", "llm_calls"
  add_foreign_key "ratings", "llm_calls"
  add_foreign_key "ratings", "stories", on_delete: :cascade
  add_foreign_key "recordings", "stories", on_delete: :cascade
  add_foreign_key "reviews", "stories", on_delete: :cascade
  add_foreign_key "stories", "books", on_delete: :cascade
  add_foreign_key "stories", "extractions", on_delete: :cascade
  add_foreign_key "stretches", "llm_calls"
  add_foreign_key "stretches", "stories", on_delete: :cascade
end

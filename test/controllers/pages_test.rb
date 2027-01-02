require "test_helper"

# Every admin page renders with a story that has been through every step.
class PagesTest < ActionDispatch::IntegrationTest
  test "each step's page and the story trace render" do
    book = create_book(counties: [ "Kerry" ])
    tale = "Long ago at Muckross the friars kept a yew tree that no one dared to cut, for one of them had said that whoever took a branch of it home would be dead before the year was out, and his own brother had been one of them."
    story = create_story(passage: create_passage(book:, text: tale), place_name: "Muckross", place_name_found: true, quote: "the friars kept a yew tree")
    FindLandmark.call(PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(7, "Muckross")))))
    DescribePlace.call(Place.find_by!(logainm_id: 7), client: FakeWikidata.new(7 => [
      wikidata_row("Q1", "Muckross", itemDescription: "townland in Kerry", image: "http://commons.wikimedia.org/wiki/Special:FilePath/M.jpg")
    ]))
    Monument.create!(source: "smr", ref: "KE071-001----", kind: "Religious house - Franciscan friars", name: "Muckross Friary", latitude: 52.0012, longitude: -9.5, lists: [ "monuments_to_visit" ])
    OsmFeature.create!(osm_type: "way", osm_id: 1, kind: "historic:monastery", name: "Muckross Abbey", latitude: 52.0, longitude: -9.501)
    MeasureBook.call(book, dictionary: Dictionary.new(%w[first paragraph]))
    kerry = Target.new(key: "kerry", name: "Kerry", county: nil, towns: [], terms: [])
    found = FindBooks.call(kerry, gutenberg: FakeGutenberg.new, archive: FakeArchive.new({ '"Kerry"' => [ archive_hit("kerry", "History of Kerry") ] }))
    RankBooks.call(kerry, client: FakeModel.new({ books: [ { id: found.first.id.to_s, relevant: true, relevance: "target_specific", work_type: "history",
                                                            place_yield: "high", note: "a county history" } ] }),
                          archive: FakeArchive.new({}, { "kerry" => { text_url: "x", text_bytes: 50_000 } }))

    [ admin_root_path, admin_book_path(book), measure_admin_book_path(book), passages_admin_book_path(book), stories_admin_book_path(book), lookups_admin_book_path(book),
      choices_admin_book_path(book), landmarks_admin_book_path(book), admin_map_path(book: book.slug), wikidata_admin_book_path(book), admin_map_path, admin_candidates_path,
      admin_candidates_path(target: "kerry", outcome: "kept"), admin_rankings_path, admin_rankings_path(target: "kerry", outcome: "shortlisted"),
      admin_landmarks_path, admin_landmarks_path(near: 999), admin_llm_call_path(Ranking.last.llm_call_id), admin_story_path(story), admin_place_path(7) ].each do |path|
      get path
      assert_response :success, path
    end
    assert_includes response.body, "A tale"
    assert_includes response.body, "townland in Kerry"
    get admin_story_path(story)
    assert_includes response.body, ChoosePlace::VERSION, "the records table gives each record's version"
    assert_includes response.body, "“#{tale}”", "what the phone would say: the book's whole sentence"
    get admin_landmarks_path(near: 7, metres: 500)
    assert_includes response.body, "Muckross Friary"
    assert_includes response.body, "Muckross Abbey"

    rated = ->(band) { { stories: [ { id: story.id.to_s, band:, reason: "Monks guard a tree no one dares cut." } ] } }
    RateStories.call([ story ], client: FakeModel.new(rated.("good_story"), rated.("set_piece"), rated.("good_story")))
    [ admin_ratings_path, admin_ratings_path(band: 4, book: book.slug), admin_ratings_path(outcome: "failed") ].each do |path|
      get path
      assert_response :success, path
    end
    get admin_ratings_path(band: 4)
    assert_includes response.body, "Monks guard a tree no one dares cut."
    assert_includes response.body, "given 4 · 5 · 4"
    get admin_story_path(story)
    assert_includes response.body, "4, a good story"

    fixes = [ { misread: "dared", correction: "dare" }, { misread: "yew tree", correction: "oak" } ]
    MendStories.call([ story ], client: FakeModel.new({ passages: [ { id: story.id.to_s, fixes:, kept: [] } ] }))
    [ admin_mendings_path, admin_mendings_path(outcome: "mended", book: book.slug), admin_mendings_path(sayable: "no") ].each do |path|
      get path
      assert_response :success, path
    end
    get admin_mendings_path
    assert_includes response.body, "1 correction made, 1 refused."
    assert_includes response.body, "changes too many letters"
    get admin_story_path(story)
    assert_includes response.body, "dared → dare"

    journey = Journey.create!(client_id: SecureRandom.uuid, started_at: 1.hour.ago, story_ids: [ story.id ])
    get admin_encounter_path
    assert_includes response.body, "A tale", "a journey lists the stories it told"
    get admin_encounter_path(lat: 52.0, lng: -9.5)
    assert_includes response.body, "The phone says"
    get admin_encounter_path(lat: 52.0, lng: -9.5, journey: journey.client_id)
    assert_includes response.body, "nothing_nearby"
    assert_includes response.body, "told on this journey"
  end
end

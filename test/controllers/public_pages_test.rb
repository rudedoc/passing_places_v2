require "test_helper"

# The public pages show only published stories: on the map, with a quote found
# in the book, from a book cleared for public release.
class PublicPagesTest < ActionDispatch::IntegrationTest
  def pinned_story(book:, **attributes)
    story = create_story(passage: create_passage(book:), place_name: "Muckross", place_name_found: true, summary: "The friars kept a yew tree.", **attributes)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(7, "Muckross"))))
    story
  end

  test "the map, a story, its place and its book show only published stories" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    story = pinned_story(book:, title: "The yew of Muckross", quote: "the friars kept a yew tree")
    misquoted = pinned_story(book:, title: "A misquoted tale", quote_found: false)
    research = create_book(title: "A Book Still in Copyright", rights_status: "internal_research", counties: [ "Kerry" ])
    held_back = pinned_story(book: research, title: "A tale held back")
    DescribePlace.call(Place.find_by!(logainm_id: 7), client: FakeWikidata.new(7 => [ wikidata_row("Q1", "Muckross", itemDescription: "townland in County Kerry") ]))

    { root_path => "The yew of Muckross", books_path => "Killarney Legends", book_path(book) => "The yew of Muckross",
      story_path(story) => "The yew of Muckross", place_path(7) => "The yew of Muckross" }.each do |path, shown|
      get path
      assert_response :success, path
      assert_includes response.body, shown, path
      assert_not_includes response.body, "A tale held back", path
      assert_not_includes response.body, "A misquoted tale", path
      assert_not_includes response.body, "Still in Copyright", path
    end

    get story_path(story)
    assert_includes response.body, "Somewhere in the townland of"
    assert_includes response.body, "“the friars kept a yew tree”"
    assert_includes response.body, "Townland in County Kerry."
    story.lookup.update!(queries: [ { "query" => "Muckross", "count" => 1 } ])
    get story_path(story)
    placed = Nokogiri::HTML(response.body).css("section").find { |section| section.text.include?("How it was placed") }.text.squish
    assert_includes placed, "It names the place “Muckross”."
    assert_includes placed, "was asked for “Muckross”: 1 place."
    assert_includes placed, "The place chosen was Muckross (townland, County Kerry), the only place Logainm gave."
    assert_includes placed, "Within 1,000 m of Logainm's point for the townland."

    [ story_path(held_back), story_path(misquoted), book_path(research), place_path(8) ].each do |path|
      get path
      assert_response :not_found, path
    end
  end

  test "a story's page shows the paragraph it was read from, the quote marked, and the whole passage" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    text = "The abbey stood by the lake.\n\nLong ago at Muckross the friars kept a yew tree\n\nthat no one dared to cut. So it grew.\n\nThe end."
    passage = create_passage(book:, text:, chapter: "MUCKROSS ABBEY,")
    story = create_story(passage:, title: "The yew of Muckross", quote: "the friars kept a yew tree that no one dared", place_name: "Muckross", place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(7, "Muckross"))))

    get story_path(story)
    page = Nokogiri::HTML(response.body)
    assert_includes response.body, "Passage 1 of 1, Muckross Abbey"
    excerpt = page.css("section div.font-book").first
    assert_equal "the friars kept a yew tree\n\nthat no one dared", excerpt.at("mark").text, "a page break mid-sentence is one paragraph"
    assert_match "So it grew.", excerpt.text
    assert_no_match "The abbey stood", excerpt.text
    assert_match "The abbey stood by the lake.", page.at("details").text
  end

  test "a story whose book names a landmark that was found is shown at it, a dot, with whose point it is" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    story = pinned_story(book:, title: "The yew of Muckross", quote: "the friars kept a yew tree", place_words: "in the friary of Muckross", place_words_found: true)
    Monument.create!(source: "smr", ref: "KE071-001----", kind: "Religious house - Franciscan friars", name: "Muckross Friary", latitude: 52.003, longitude: -9.5)
    assert FindLandmark.call(story.pin).found?

    get story_path(story)
    assert_includes response.body, "At Muckross Friary in"
    assert_includes response.body, "The dot marks Muckross Friary, which the book names"
    assert_includes response.body, "Sites and Monuments Record, KE071-001---- (CC BY 4.0)"
    get root_path
    mark = JSON.parse(Nokogiri::HTML(response.body).at("[data-marks-points-value]")["data-marks-points-value"]).sole
    assert_equal [ 52.003, 0 ], [ mark["lat"], mark["metres"] ]
  end

  test "a story Logainm places only in a county is shown, on the map, at the building its book names" do
    book = create_book(title: "The Rising", counties: [ "Dublin" ])
    story = create_story(passage: create_passage(book:), title: "The flag on the Post Office", place_name: "G.P.O.", place_name_found: true)
    pin = PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(9, "Dublin", category: "county", county: nil))))
    OsmFeature.create!(osm_type: "node", osm_id: 1, kind: "heritage", name: "General Post Office", tags: { "heritage" => "4" },
                       county: "Dublin", latitude: 53.3498, longitude: -6.2603)
    assert_not pin.pinned?
    assert FindLandmark.call(pin).found?

    get story_path(story)
    assert_includes response.body, "At General Post Office in"
    assert_includes response.body, "County Dublin"
    assert_includes response.body, "OpenStreetMap, node/1 (© OpenStreetMap contributors, ODbL)"
    get root_path
    mark = JSON.parse(Nokogiri::HTML(response.body).at("[data-marks-points-value]")["data-marks-points-value"]).sole
    assert_equal [ 53.3498, 0 ], [ mark["lat"], mark["metres"] ]
  end

  test "how it works counts every step down to the stories the map shows" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    pinned_story(book:, title: "The yew of Muckross")
    pinned_story(book:, title: "A misquoted tale", quote_found: false)
    pinned_story(book: create_book(title: "A Book Still in Copyright", rights_status: "internal_research", counties: [ "Kerry" ]), title: "A tale held back")

    stories = Funnel.new.stories.stages
    assert_equal [ 3, 2, 2, 2, 2, 2, 1 ], stories.map(&:count)
    assert_equal Story.published.count, stories.last.count
    assert_equal({ "quote not found word for word" => 1 }, stories.second.dropped)
    assert_equal({ "from a book still in copyright" => 1 }, stories.last.dropped)

    get funnel_path
    assert_response :success
    assert_includes response.body, "From the books to the map"
    assert_not_includes response.body, "A tale held back"
  end
end

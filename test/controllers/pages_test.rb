require "test_helper"

# Every page renders with a story that has been through every step.
class PagesTest < ActionDispatch::IntegrationTest
  test "each step's page and the story trace render" do
    book = create_book(counties: [ "Kerry" ])
    story = create_story(passage: create_passage(book:), place_name: "Muckross", place_name_found: true, quote: "the friars kept a yew tree")
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(7, "Muckross"))))
    DescribePlace.call(Place.find_by!(logainm_id: 7), client: FakeWikidata.new(7 => [
      wikidata_row("Q1", "Muckross", itemDescription: "townland in Kerry", image: "http://commons.wikimedia.org/wiki/Special:FilePath/M.jpg")
    ]))
    MeasureBook.call(book, dictionary: Dictionary.new(%w[first paragraph]), place_names: PlaceNames.new({}, Set.new))

    [ root_path, book_path(book), measure_book_path(book), measurements_path, passages_book_path(book), stories_book_path(book), lookups_book_path(book),
      choices_book_path(book), map_book_path(book), wikidata_book_path(book), map_path, story_path(story), place_path(7) ].each do |path|
      get path
      assert_response :success, path
    end
    assert_includes response.body, "A tale"
    assert_includes response.body, "townland in Kerry"
  end
end

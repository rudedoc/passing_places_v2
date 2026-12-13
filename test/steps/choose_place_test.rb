require "test_helper"

class ChoosePlaceTest < ActiveSupport::TestCase
  test "chooses the candidate inside the larger place the book names" do
    story = create_story(place_name: "Ross", within: "near Killarney", within_found: true, place_type: "castle")
    lookup = lookup_with(story, logainm(1, "Ross", within: [ "Killarney" ]), logainm(2, "Ross", county: "Meath"))

    choice = ChoosePlace.call(lookup)

    assert_equal 1, choice.logainm_id
    assert_equal "within", choice.rule
    assert_equal "within", choice.considered.find { |entry| entry["logainm_id"] == 2 }["dropped_by"]
  end

  test "keeps the book's counties, then the kind of place" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Kerry" ])), place_name: "Ross", place_type: "castle")
    lookup = lookup_with(story, logainm(1, "Ross"), logainm(2, "Ross", category: "castle"), logainm(3, "Ross", category: "castle", county: "Meath"))

    choice = ChoosePlace.call(lookup)

    assert_equal 2, choice.logainm_id
    assert_equal "book_area+type", choice.rule
  end

  test "chooses none when no candidate is in the book's counties" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Sligo" ])), place_name: "Lough Gill")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Lough Gill")))

    assert_nil choice.logainm_id
    assert_equal "outside_book_area", choice.rule
  end

  test "chooses none when several candidates remain" do
    story = create_story(place_name: "Ross")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Ross"), logainm(2, "Ross", county: "Meath")))

    assert_equal "ambiguous", choice.rule
    assert_nil choice.logainm_id
  end

  test "ignores a larger place the book does not name" do
    story = create_story(place_name: "Ross", within: "Kerry", within_found: false)
    assert_equal "ambiguous", ChoosePlace.call(lookup_with(story, logainm(1, "Ross"), logainm(2, "Ross", county: "Meath"))).rule
  end
end

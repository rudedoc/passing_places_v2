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

  test "drops a street named after the place, unless the story is about a street" do
    places = [ logainm(1, "Dunsoghly", county: "Dublin", lat: 53.429, lng: -6.318),
               logainm(2, "Dunsoghly", category: "street", county: "Dublin", lat: 53.6, lng: -6.2) ]

    castle = ChoosePlace.call(lookup_with(create_story(place_name: "Dunsoghly", place_type: "castle"), *places))
    assert_equal [ 1, "not_street" ], [ castle.logainm_id, castle.rule ]

    street = ChoosePlace.call(lookup_with(create_story(place_name: "Dunsoghly", place_type: "street or building"), *places))
    assert_equal [ 2, "type" ], [ street.logainm_id, street.rule ]
  end

  test "chooses the settlement among one place's units" do
    story = create_story(place_name: "Finglas", place_type: "other")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Finglas", category: "civil parish", county: "Dublin", lat: 53.419, lng: -6.313),
                                          logainm(2, "Finglas", category: "population centre", county: "Dublin", lat: 53.389, lng: -6.301),
                                          logainm(3, "Finglas", county: "Dublin", lat: 53.392, lng: -6.305)))

    assert_equal [ 2, "same_place" ], [ choice.logainm_id, choice.rule ]
    assert_equal "same_place", choice.considered.find { |entry| entry["logainm_id"] == 1 }["dropped_by"]
  end

  test "drops a modern administrative area before deciding a place's units are one place" do
    story = create_story(place_name: "Trim", place_type: "other")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Trim", category: "town", county: "Meath", lat: 53.556, lng: -6.782),
                                          logainm(2, "Trim", category: "civil parish", county: "Meath", lat: 53.552, lng: -6.832),
                                          logainm(3, "Trim", county: "Meath", lat: 53.557, lng: -6.793),
                                          logainm(4, "Trim", category: "municipal district", county: "Meath", lat: 53.500, lng: -6.857)))

    assert_equal [ 1, "not_modern+same_place" ], [ choice.logainm_id, choice.rule ]
    assert_equal "not_modern", choice.considered.find { |entry| entry["logainm_id"] == 4 }["dropped_by"]
  end

  test "keeps namesakes apart: the same name in two parts of a county is ambiguous" do
    story = create_story(place_name: "Jamestown")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Jamestown", category: "civil parish", county: "Dublin", lat: 53.486, lng: -6.226),
                                          logainm(2, "Jamestown", county: "Dublin", lat: 53.252, lng: -6.313)))

    assert_equal "ambiguous", choice.rule
  end
end

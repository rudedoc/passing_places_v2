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
    assert_equal "not in Sligo, nor a city, town or county", choice.considered.first["why"]
  end

  test "with no candidate in the book's counties, keeps a city, town or county elsewhere, never a townland" do
    meath = create_book(counties: [ "Meath" ])
    story = create_story(passage: create_passage(book: meath), place_name: "Dublin", place_type: "town or village")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Dublin", category: "barony", county: "Dublin"),
                                          logainm(2, "Dublin", category: "city", county: "Dublin")))

    assert_equal [ 2, "city_elsewhere" ], [ choice.logainm_id, choice.rule ]
    assert_equal "not in Meath, nor a city, town or county", choice.considered.find { |entry| entry["logainm_id"] == 1 }["why"]

    dunran = create_story(passage: create_passage(book: create_book(counties: [ "Dublin" ])), place_name: "Dunran", within: "Wicklow", within_found: true)
    choice = ChoosePlace.call(larger_lookup(dunran, "Wicklow", [ logainm(4, "Wicklow", category: "town", county: "Wicklow"), logainm(5, "Wicklow", category: "county") ]))
    assert_equal [ 5, "county" ], [ choice.logainm_id, choice.rule ], "the book gives only the county, so not its town"

    pigeonhouse = create_story(passage: create_passage(book: create_book(counties: [ "Dublin" ])), place_name: "Pigeonhouse")
    assert_equal "outside_book_area", ChoosePlace.call(lookup_with(pigeonhouse, logainm(3, "Pigeonhouse", county: "Offaly"))).rule
  end

  test "prefers the town the book's name is an old name of to the places that bear it now" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Dublin" ])), place_name: "Kingstown")
    places = [ logainm(1, "Kingstown", county: "Dublin", lat: 53.27), logainm(2, "Kingstown", county: "Dublin", lat: 53.53),
               logainm(3, "Dún Laoghaire", category: "town", county: "Dublin", lat: 53.29) ].each { |data| Place.record!(data) }
    via = "OpenStreetMap gives “Kingstown” as an old name of Dún Laoghaire (node/9)"
    lookup = Lookup.create!(story:, status: "found", lookup_version: "test", logainm_ids: [ 3, 1, 2 ],
                            queries: [ { "query" => "Dún Laoghaire", "count" => 1, "old_name" => "Kingstown", "logainm_ids" => [ 3 ], "via" => via },
                                       { "query" => "Kingstown", "count" => 2 } ])

    choice = ChoosePlace.call(lookup)
    assert_equal [ 3, "old_name" ], [ choice.logainm_id, choice.rule ]
    assert_equal "Chose Dún Laoghaire, town, Dublin: #{via}; the one candidate left after old_name.", choice.reason
    assert_equal 3, places.size
  end

  test "reads an old county name as today's" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Meath" ])), place_name: "Durrow",
                         within: "King's County", within_found: true)
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Durrow", category: "civil parish", county: "Laois"),
                                          logainm(2, "Durrow", category: "civil parish", county: "Offaly")))

    assert_equal [ 2, "within" ], [ choice.logainm_id, choice.rule ]
  end

  test "chooses no street named after a place the book area dropped, unless the story is about a street" do
    book = create_book(counties: [ "Meath" ])
    candidates = -> { [ logainm(1, "Knockmaroon", category: "locality", county: "Dublin"), logainm(2, "Knockmaroon", category: "street", county: "Meath") ] }

    choice = ChoosePlace.call(lookup_with(create_story(passage: create_passage(book:), place_name: "Knockmaroon"), *candidates.call))
    assert_nil choice.logainm_id
    assert_equal "named_after", choice.rule
    assert_match "Knockmaroon, locality, Dublin bears its name", choice.reason
    assert_equal "named_after", choice.considered.find { |entry| entry["logainm_id"] == 2 }["dropped_by"]

    street = create_story(passage: create_passage(book:), place_name: "Knockmaroon", place_type: "street or building")
    assert_equal 2, ChoosePlace.call(lookup_with(street, *candidates.call)).logainm_id
    grafton = create_story(passage: create_passage(book: create_book(counties: [ "Dublin" ])), place_name: "Grafton Street")
    assert_equal 3, ChoosePlace.call(lookup_with(grafton, logainm(3, "Grafton Street", category: "street", county: "Dublin"))).logainm_id
  end

  test "keeps the county the book's own words name before the counties the book is about" do
    book = create_book(counties: [ "Meath" ])
    candidates = [ logainm(1, "Knockmaroon", category: "locality", county: "Dublin"), logainm(2, "Knockmaroon", category: "street", county: "Meath") ]
    story = create_story(passage: create_passage(book:), place_name: "Knockmaroon",
                         place_words: "at Knockmaroon, in the Phoenix Park, near Dublin", place_words_found: true)

    choice = ChoosePlace.call(lookup_with(story, *candidates))
    assert_equal [ 1, "county_named" ], [ choice.logainm_id, choice.rule ]

    unfound = create_story(passage: create_passage(book:), place_name: "Knockmaroon", place_words: "near Dublin", place_words_found: false)
    assert_equal "named_after", ChoosePlace.call(lookup_with(unfound, *candidates)).rule, "words not found in the book are no evidence"
    own_name = create_story(passage: create_passage(book:), place_name: "Dublin Road", place_words: "on the Dublin Road", place_words_found: true)
    assert_equal 4, ChoosePlace.call(lookup_with(own_name, logainm(3, "Dublin Road", category: "street", county: "Dublin"),
                                                 logainm(4, "Dublin Road", category: "street", county: "Meath"))).logainm_id, "its own name is not a county named"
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

  test "for the larger place, keeps towns, parishes, baronies and counties, prefers the county, and says so" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Dublin" ])),
                         place_name: "Glennasmole", place_type: "valley or pass", within: "Dublin", within_found: true)
    places = [ logainm(1, "Dublin", category: "city", county: "Dublin", lat: 53.35, lng: -6.26),
               { **logainm(2, "Dublin", category: "county", lat: 53.4, lng: -6.3), "includedIn" => [] },
               logainm(3, "Dublin Street", category: "street", county: "Dublin", lat: 53.3, lng: -6.2),
               logainm(6, "Dublin", category: "townland", county: "Kerry") ]
    choice = ChoosePlace.call(larger_lookup(story, "Dublin", places))
    assert_equal [ 2, "book_area+type+county" ], [ choice.logainm_id, choice.rule ], "the county lies in itself, so in the book's area"
    assert_match "the larger place the book gives, “Dublin”", choice.reason

    town = ChoosePlace.call(larger_lookup(create_story(place_name: "St. Tateick's", within: "Trim", within_found: true), "Trim",
                                          [ logainm(4, "Trim", category: "town", county: "Dublin") ]))
    assert_equal 4, town.logainm_id
  end

  test "chooses none when the larger place is no town, parish, barony or county" do
    story = create_story(place_name: "Protestant Church", within: "Gibraltar", within_found: true)
    choice = ChoosePlace.call(larger_lookup(story, "Gibraltar", [ logainm(5, "Gibraltar", category: "townland", county: "Dublin") ]))
    assert_equal [ nil, "not_found" ], [ choice.logainm_id, choice.rule ]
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

  test "counts a county among its namesake town's units by containing it, as its point is its middle" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Dublin" ])), place_name: "Dublin")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Dublin", category: "city", county: "Dublin", lat: 53.35, lng: -6.26),
                                          logainm(2, "Dublin", category: "barony", county: "Dublin", lat: 53.36, lng: -6.27),
                                          { **logainm(3, "Dublin", category: "county", lat: 53.42, lng: -6.24), "includedIn" => [] }))
    assert_equal [ 1, "same_place" ], [ choice.logainm_id, choice.rule ]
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

  private

  def larger_lookup(story, name, places)
    places.each { |data| Place.record!(data) }
    Lookup.create!(story:, status: "found", logainm_ids: places.map { |data| data["id"] }, lookup_version: "test",
                   queries: [ { "query" => story.place_name, "count" => 0 }, { "query" => name, "count" => places.size, "larger" => true } ])
  end
end

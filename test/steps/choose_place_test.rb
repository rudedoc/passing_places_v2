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

  test "in a book about the diocese of Meath, Meath is the diocese: the county of it with a parish of the name, else County Meath" do
    book = create_book(title: "The Diocese of Meath", counties: [ "Meath", "Westmeath", "Offaly" ])
    townland, parish = logainm(1, "Mayne", category: "townland", county: "Meath"), logainm(2, "Mayne", category: "civil parish", county: "Westmeath")
    choose = ->(within, *places) { ChoosePlace.call(lookup_with(create_story(passage: create_passage(book:), place_name: "Mayne", within:, within_found: true), *places)) }

    assert_equal [ 2, "diocese" ], choose.("Meath", townland, parish).then { [ _1.logainm_id, _1.rule ] }
    assert_equal [ 1, "diocese" ], choose.("the diocese of Meath", townland, logainm(3, "Mayne", category: "townland", county: "Westmeath")).then { [ _1.logainm_id, _1.rule ] }
    assert_equal [ 1, "within" ], choose.("County Meath", townland, parish).then { [ _1.logainm_id, _1.rule ] }
  end

  test "keeps the book's counties, then the kind of place" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Kerry" ])), place_name: "Ross", place_type: "castle")
    lookup = lookup_with(story, logainm(1, "Ross"), logainm(2, "Ross", category: "castle"), logainm(3, "Ross", category: "castle", county: "Meath"))

    choice = ChoosePlace.call(lookup)

    assert_equal 2, choice.logainm_id
    assert_equal "book_area+type", choice.rule
  end

  test "chooses none when no candidate is in the book's counties" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Sligo" ])), place_name: "Ross")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Ross")))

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

    town = ChoosePlace.call(larger_lookup(create_story(place_name: "St. Tateick's", within: "Trim", within_found: true, place_words: "St. Tateick's in Trim",
                                                       place_words_found: true), "Trim", [ logainm(4, "Trim", category: "town", county: "Dublin") ]))
    assert_equal 4, town.logainm_id
  end

  test "chooses no town for the larger place unless the book's words for where or the quote name it" do
    trim = logainm(4, "Trim", category: "town", county: "Meath")
    unsaid = ChoosePlace.call(larger_lookup(create_story(place_name: "Mount Venus", within: "Trim", within_found: true, place_words: "at Mount Venus",
                                                         place_words_found: true), "Trim", [ trim ]))
    assert_equal [ nil, "larger_unsaid" ], [ unsaid.logainm_id, unsaid.rule ]

    quoted = ChoosePlace.call(larger_lookup(create_story(place_name: "Mount Venus", within: "Trim", within_found: true, quote: "the road out of Trim to the hill"),
                                            "Trim", [ trim ]))
    assert_equal 4, quoted.logainm_id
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

  test "chooses the city the book names over a street of the name outside it, when the book's name is a street's" do
    city = ->(data) { data.tap { |place| place["includedIn"] << { "nameEN" => "Dublin", "category" => { "nameEN" => "city" } } } }
    Place.record!(logainm(9, "Dublin", category: "city", county: "Dublin", lat: 53.35, lng: -6.24))
    book = create_book(counties: [ "Dublin" ])
    story = ->(name) { create_story(passage: create_passage(book:), place_name: name, within: "Dublin", within_found: true) }

    howth = ChoosePlace.call(lookup_with(story.("Abbey-street"), logainm(1, "Abbey Street", category: "street", county: "Dublin", within: [ "Howth" ], lat: 53.387, lng: -6.065)))
    assert_equal [ 9, "city_street" ], [ howth.logainm_id, howth.rule ]
    assert_match "is not in the city", howth.reason
    assert_equal "city_street", howth.considered.find { |entry| entry["logainm_id"] == 1 }["dropped_by"]

    grafton = ChoosePlace.call(lookup_with(story.("Grafton Street"), city.(logainm(2, "Grafton Street", category: "street", county: "Dublin", lat: 53.341, lng: -6.261))))
    assert_equal 2, grafton.logainm_id, "a street in the city is kept"
    crinken = ChoosePlace.call(lookup_with(story.("Crinken"), logainm(3, "Crinken", category: "street", county: "Dublin", lat: 53.24, lng: -6.13)))
    assert_equal 3, crinken.logainm_id, "a name that is no street's is left to its street (PinPlace widens it)"
    county = create_story(passage: create_passage(book:), place_name: "Abbey-street", within: "County Dublin", within_found: true)
    assert_equal 4, ChoosePlace.call(lookup_with(county, logainm(4, "Abbey Street", category: "street", county: "Dublin", lat: 53.387, lng: -6.065))).logainm_id, "the county is not the city"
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

  test "drops a namesake far from the larger place the book gives, and chooses from the larger place if none is near" do
    book = create_book(counties: [ "Dublin" ])
    tallaght = logainm(9, "Tallaght", category: "civil parish", county: "Dublin", lat: 53.27, lng: -6.36)
    anne = logainm(1, "Saint Anne's", category: "civil parish", county: "Dublin", lat: 53.34, lng: -6.26)
    story = create_story(passage: create_passage(book:), place_name: "Monastery of St. Anne's", within: "Tallaght", within_found: true)
    choice = ChoosePlace.call(around_lookup(story, [ anne ], "Tallaght", [ tallaght ]))

    assert_equal [ 9, "far" ], [ choice.logainm_id, choice.rule ]
    assert_equal "far", choice.considered.find { |entry| entry["logainm_id"] == 1 }["dropped_by"]
    assert_match "all lie far from “Tallaght”", choice.reason

    near = logainm(2, "Saint Anne's", category: "townland", county: "Dublin", lat: 53.25, lng: -6.35)
    kept = ChoosePlace.call(around_lookup(create_story(passage: create_passage(book:), place_name: "St. Anne's", within: "Tallaght", within_found: true),
                                          [ anne, near ], "Tallaght", [ tallaght ]))
    assert_equal [ 2, "near" ], [ kept.logainm_id, kept.rule ]
  end

  test "keeps a town by the book's own name, however far from the larger place" do
    blackrock = logainm(9, "Blackrock", category: "population centre", county: "Dublin", lat: 53.30, lng: -6.18)
    bray = logainm(1, "Bray", category: "town", county: "Wicklow", lat: 53.20, lng: -6.10)
    story = create_story(place_name: "Bray", within: "Blackrock", within_found: true)
    assert_equal 1, ChoosePlace.call(around_lookup(story, [ bray ], "Blackrock", [ blackrock ])).logainm_id
  end

  test "keeps the county when the book's name says County" do
    story = create_story(place_name: "County Wicklow")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Wicklow", category: "town", county: "Wicklow", lat: 52.98, lng: -6.04),
                                          { **logainm(2, "Wicklow", category: "county", lat: 52.95, lng: -6.40), "includedIn" => [] }))
    assert_equal [ 2, "county_word" ], [ choice.logainm_id, choice.rule ]
  end

  test "keeps the parish when the book's words say the parish of the name" do
    story = create_story(place_name: "Church of St. John", within: "Donnybrook", within_found: true, place_words_found: true,
                         place_words: "is in the parish of Donnybrook, close to the seashore")
    places = [ logainm(1, "Donnybrook", category: "civil parish", county: "Dublin", lat: 53.33, lng: -6.22),
               logainm(2, "Donnybrook", category: "population centre", county: "Dublin", lat: 53.32, lng: -6.23) ]
    choice = ChoosePlace.call(larger_lookup(story, "Donnybrook", places))
    assert_equal [ 1, "type" ], [ choice.logainm_id, choice.rule ]
  end

  test "chooses no town elsewhere when towns of the name lie in two counties, nor where the book's words make it a river" do
    dublin = create_book(counties: [ "Dublin" ])
    aughrim = create_story(passage: create_passage(book: dublin), place_name: "Aughrim")
    choice = ChoosePlace.call(lookup_with(aughrim, logainm(1, "Aughrim", category: "town", county: "Wicklow"),
                                          logainm(2, "Aughrim", category: "population centre", county: "Galway")))
    assert_equal [ nil, "ambiguous" ], [ choice.logainm_id, choice.rule ]
    assert_match "lie in Wicklow and Galway", choice.reason

    shannon = create_story(passage: create_passage(book: dublin, text: "They crossed the Shannon at Athlone, and the Shannon was in flood."), place_name: "Shannon")
    choice = ChoosePlace.call(lookup_with(shannon, logainm(3, "Shannon", category: "town", county: "Clare")))
    assert_equal [ nil, "outside_book_area" ], [ choice.logainm_id, choice.rule ]
    river = create_story(passage: create_passage(book: dublin, text: "He drowned in the river Shannon."), place_name: "Shannon")
    assert_equal "outside_book_area", ChoosePlace.call(lookup_with(river, logainm(3, "Shannon", category: "town", county: "Clare"))).rule
    black = create_story(passage: create_passage(book: dublin, text: "They forded the river Black Water by night."), place_name: "Black Water")
    assert_equal "outside_book_area", ChoosePlace.call(lookup_with(black, logainm(5, "Black Water", category: "town", county: "Clare"))).rule
    town = create_story(passage: create_passage(book: dublin, text: "He landed at Shannon and drove to Ennis."), place_name: "Shannon", place_type: "river")
    assert_equal 3, ChoosePlace.call(lookup_with(town, logainm(3, "Shannon", category: "town", county: "Clare"))).logainm_id, "the model's kind is not evidence"

    village = create_story(passage: create_passage(book: dublin), place_name: "Glencullen", place_type: "valley or pass")
    choice = ChoosePlace.call(lookup_with(village, logainm(4, "Glencullen", category: "town", county: "Wicklow")))
    assert_equal 4, choice.logainm_id, "the model has called villages valleys"
  end

  test "chooses no townland in the book's counties when the name is a town outside them" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Meath" ])), place_name: "Baldoyle")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Baldoyle or Curtistown Lower", county: "Meath"),
                                          logainm(2, "Baldoyle", category: "population centre", county: "Dublin")))
    assert_equal [ nil, "ambiguous" ], [ choice.logainm_id, choice.rule ]
    assert_match "is a townland, and Baldoyle, population centre, Dublin is a town", choice.reason
  end

  test "chooses no parish alone in the book's counties when the name is a town outside them" do
    book = create_book(counties: [ "Wicklow", "Wexford" ])
    story = create_story(passage: create_passage(book:), place_name: "Hacketstown")
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Hacketstown", category: "civil parish", county: "Wicklow"),
                                          logainm(2, "Hacketstown", category: "town", county: "Carlow")))
    assert_equal [ nil, "ambiguous" ], [ choice.logainm_id, choice.rule ]
    assert_match "is a parish, and Hacketstown, town, Carlow is a town", choice.reason

    place = create_story(passage: create_passage(book:), place_name: "Kilberry")
    choice = ChoosePlace.call(lookup_with(place, logainm(3, "Kilberry", category: "civil parish", county: "Wicklow"),
                                          logainm(4, "Kilberry", category: "townland", county: "Wicklow"),
                                          logainm(5, "Kilberry", category: "town", county: "Kildare")))
    assert_not_equal "ambiguous", choice.rule, "a parish with a townland of the name is a place"
  end

  test "in a book about all of Ireland with no larger place, chooses no street, bridge, church site or saint's parish alone" do
    book = create_book(counties: [])
    choose = ->(name, *places) { ChoosePlace.call(lookup_with(create_story(passage: create_passage(book:), place_name: name), *places)) }

    choice = choose.("Bryan's bridge", logainm(1, "Bryan's Bridge", category: "bridge", county: "Donegal"))
    assert_equal [ nil, "ambiguous" ], [ choice.logainm_id, choice.rule ]
    assert_match "is a bridge, and the book, about all of Ireland, gives no larger place", choice.reason
    assert_nil choose.("St. Patrick's church", logainm(2, "St. Patrick's Church", category: "ecclesiastical site", county: "Leitrim")).logainm_id
    assert_nil choose.("St. Thomas's Island", logainm(3, "Saint Thomas's", category: "civil parish", county: "Dublin")).logainm_id
    assert_nil choose.("Muskerry", logainm(4, "Muskerry", category: "street", county: "Cork")).logainm_id
    assert_equal 5, choose.("Mellifont Abbey", logainm(5, "Mellifont Abbey", category: "monument", county: "Louth")).logainm_id
    assert_equal 6, choose.("Kilsaran", logainm(6, "Kilsaran", category: "civil parish", county: "Louth")).logainm_id, "a parish not named for a saint"

    in_book = create_story(passage: create_passage(book: create_book(counties: [ "Leitrim" ])), place_name: "St. Patrick's church")
    assert_equal 7, ChoosePlace.call(lookup_with(in_book, logainm(7, "St. Patrick's Church", category: "ecclesiastical site", county: "Leitrim"))).logainm_id
  end

  test "in a book about all of Ireland with no larger place, chooses no townland alone, and a city or town over a townland not its own" do
    book = create_book(counties: [])
    oxford = create_story(passage: create_passage(book:), place_name: "Oxford")
    choice = ChoosePlace.call(lookup_with(oxford, logainm(1, "Oxford", county: "Mayo")))
    assert_equal [ nil, "ambiguous" ], [ choice.logainm_id, choice.rule ]
    assert_match "is a townland, and the book, about all of Ireland, gives no larger place", choice.reason

    limerick = create_story(passage: create_passage(book:), place_name: "Limerick", place_type: "townland")
    choice = ChoosePlace.call(lookup_with(limerick, logainm(2, "Limerick", county: "Wexford", lat: 52.30, lng: -6.50),
                                          logainm(3, "Limerick", category: "city", county: "Limerick", lat: 52.66, lng: -8.63)))
    assert_equal [ 3, "all_ireland" ], [ choice.logainm_id, choice.rule ]

    dromore = create_story(passage: create_passage(book:), place_name: "Dromore", place_type: "townland")
    choice = ChoosePlace.call(lookup_with(dromore, logainm(4, "Dromore", county: "Down", lat: 54.11, lng: -6.27),
                                          logainm(5, "Dromore", category: "town", county: "Down", lat: 54.41, lng: -6.15)))
    assert_equal 5, choice.logainm_id, "a townland 34 km off in the town's county is not its own"

    loughrea = create_story(passage: create_passage(book:), place_name: "Loughrea", place_type: "townland")
    choice = ChoosePlace.call(lookup_with(loughrea, logainm(6, "Loughrea", county: "Galway", lat: 53.199, lng: -8.570),
                                          logainm(7, "Loughrea", category: "town", county: "Galway", lat: 53.197, lng: -8.567)))
    assert_equal 6, choice.logainm_id, "the town's own townland stays a candidate"

    tralee = create_story(passage: create_passage(book:), place_name: "Tralee", within: "Kerry", within_found: true)
    choice = ChoosePlace.call(lookup_with(tralee, logainm(8, "Tralee", county: "Kerry")))
    assert_equal 8, choice.logainm_id, "a townland inside the larger place the book names is chosen"
  end

  private

  def around_lookup(story, places, name, around)
    (places + around).each { |data| Place.record!(data) }
    Lookup.create!(story:, status: "found", logainm_ids: places.map { |data| data["id"] }, lookup_version: "test",
                   queries: [ { "query" => story.place_name, "count" => places.size },
                              { "query" => name, "count" => around.size, "around" => true, "logainm_ids" => around.map { |data| data["id"] } } ])
  end

  test "a larger place that holds the candidate decides, whatever counties the book is about" do
    story = create_story(passage: create_passage(book: create_book(counties: [ "Clare" ])), place_name: "Thomond Bridge", within: "Limerick", within_found: true)
    choice = ChoosePlace.call(lookup_with(story, logainm(1, "Thomond Bridge", category: "bridge", county: "Limerick")))
    assert_equal 1, choice.logainm_id
  end

  test "does not read the story's own name in the larger place as a place it lies in" do
    book = create_book(counties: [ "Dublin" ])
    town = logainm(1, "Clondalkin", category: "population centre", county: "Dublin", lat: 53.32, lng: -6.39)
    townland = logainm(2, "Clondalkin", county: "Dublin", within: [ "Clondalkin" ], lat: 53.33, lng: -6.40)
    story = create_story(passage: create_passage(book:), place_name: "Clondalkin", within: "Clondalkin parish", within_found: true)
    assert_equal [ 1, "same_place" ], ChoosePlace.call(lookup_with(story, town, townland)).then { [ _1.logainm_id, _1.rule ] }
  end

  def larger_lookup(story, name, places)
    places.each { |data| Place.record!(data) }
    Lookup.create!(story:, status: "found", logainm_ids: places.map { |data| data["id"] }, lookup_version: "test",
                   queries: [ { "query" => story.place_name, "count" => 0 }, { "query" => name, "count" => places.size, "larger" => true } ])
  end
end

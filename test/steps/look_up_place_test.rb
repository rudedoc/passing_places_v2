require "test_helper"

class LookUpPlaceTest < ActiveSupport::TestCase
  test "tries plainer names until Logainm answers, and keeps every name tried" do
    story = create_story(place_name: "Muckross Abbey", place_name_found: true)
    client = FakeLogainm.new("muckross" => [ logainm(1, "Muckross"), logainm(2, "Muckross", county: "Donegal") ])

    lookup = LookUpPlace.call(story, client:)

    assert_equal "found", lookup.status
    assert_equal [ 1, 2 ], lookup.logainm_ids
    assert_equal [ { "query" => "Muckross Abbey", "count" => 0 }, { "query" => "Muckross", "count" => 2 } ], lookup.queries
    LookUpPlace.call(story, client:)
    assert_equal [ "muckross abbey", "muckross" ], client.asked, "each name is asked of Logainm once"
  end

  test "tries the other names the book gives the place, after the place name" do
    story = create_story(place_name: "Monkstown", place_name_found: true, other_names: [ "Carrickbrennan" ])
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("carrickbrennan" => [ logainm(3, "Carrickbrennan") ]))

    assert_equal [ 3 ], lookup.logainm_ids
    assert_equal %w[Monkstown Carrickbrennan], lookup.queries.map { |query| query["query"] }
  end

  test "does not try an other name with no capital letter: it describes the place, and does not name it" do
    story = create_story(place_name: "Rhodes", place_name_found: true, other_names: [ "the island" ])
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("the island" => [ logainm(4, "North Bull or The Island") ]))

    assert_equal "not_found", lookup.status
    assert_equal %w[Rhodes], lookup.queries.map { |query| query["query"] }
  end

  test "tries a longer form of the place name the book gives before the place name" do
    story = create_story(place_name: "Dominick Street", place_name_found: true, other_names: [ "Lower Dominick Street" ])
    client = FakeLogainm.new("dominick street" => [ logainm(1, "Dominick Street") ], "dominick street lower" => [ logainm(2, "Dominick Street Lower") ])
    lookup = LookUpPlace.call(story, client:)

    assert_equal [ 2 ], lookup.logainm_ids
    assert_equal [ "Lower Dominick Street", "Dominick Street Lower" ], lookup.queries.map { |query| query["query"] }
  end

  test "tries the larger place the book gives when the name itself is not found, and marks it" do
    story = create_story(place_name: "Sackville Street", place_name_found: true, within: "City of Dublin", within_found: true)
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("dublin" => [ logainm(4, "Dublin", category: "city", county: "Dublin") ]))

    assert_equal [ "found", [ 4 ] ], [ lookup.status, lookup.logainm_ids ]
    assert_equal [ "Sackville Street", "Sackvile Street", "Sackville Stret", "Sackvylle Street", "Sackvill Street", "City of Dublin", "Dublin" ], lookup.queries.map { |query| query["query"] }
    assert_equal [ nil, nil, nil, nil, nil, true, true ], lookup.queries.map { |query| query["larger"] }
    assert_equal [ nil, true, true, true, true, nil, nil ], lookup.queries.map { |query| query["respelt"] }
    assert lookup.larger_place?
  end

  test "does not try a larger place the book does not contain" do
    story = create_story(place_name: "Sackville Street", place_name_found: true, within: "Dublin", within_found: false)
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("dublin" => [ logainm(4, "Dublin") ]))
    assert_equal "not_found", lookup.status
    assert_not lookup.larger_place?
  end

  test "tries the name respelt, a doubled letter single, when the book's spelling finds nothing" do
    story = create_story(place_name: "Glennasmole", place_name_found: true)
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("glenasmole" => [ logainm(5, "Glenasmole", category: "valley", county: "Dublin") ]))
    assert_equal [ "found", [ 5 ] ], [ lookup.status, lookup.logainm_ids ]
    assert_equal [ [ "Glennasmole", nil ], [ "Glenasmole", true ] ], lookup.queries.map { |query| query.values_at("query", "respelt") }
  end

  test "adds the town OpenStreetMap gives the book's name as an old name of, if Logainm has it there by today's name" do
    OsmFeature.create!(osm_type: "node", osm_id: 9, kind: "place:town", name: "Dún Laoghaire", tags: { "old_name" => "Kingstown", "old_name:-1821" => "Dunleary", "old_name:source" => "Kingstown" },
                       latitude: 53.293, longitude: -6.135, county: "Dublin")
    client = FakeLogainm.new("kingstown" => [ logainm(1, "Kingstown", county: "Dublin", lat: 53.269, lng: -6.249) ],
                             "dún laoghaire" => [ logainm(2, "Dún Laoghaire", category: "town", county: "Dublin", lat: 53.287, lng: -6.148),
                                                  logainm(3, "Dún Laoghaire", category: "townland", county: "Dublin", lat: 53.287, lng: -6.148),
                                                  logainm(4, "Dún Laoghaire", category: "town", county: "Cork", lat: 51.9, lng: -8.47) ])

    lookup = LookUpPlace.call(create_story(place_name: "Kingstown", place_name_found: true), client:)
    assert_equal [ "found", [ 2, 1 ] ], [ lookup.status, lookup.logainm_ids ], "the town by today's name, near OpenStreetMap's, then the book's name"
    assert_equal({ "query" => "Dún Laoghaire", "count" => 1, "old_name" => "Kingstown", "logainm_ids" => [ 2 ],
                   "via" => "OpenStreetMap gives “Kingstown” as an old name of Dún Laoghaire (node/9)" }, lookup.queries.first)

    alone = LookUpPlace.call(create_story(place_name: "Dunleary", place_name_found: true), client: FakeLogainm.new({}))
    assert_equal [ "found", [ 2 ] ], [ alone.status, alone.logainm_ids ], "found by today's name when Logainm has nothing by the book's"
  end

  test "the book's county, when OpenStreetMap holds a building there by the book's name; not for a place abroad" do
    book = create_book(counties: [ "Dublin" ])
    OsmFeature.create!(osm_type: "way", osm_id: 1, kind: "named:amenity:university", name: "Royal College of Surgeons in Ireland",
                       tags: {}, latitude: 53.339, longitude: -6.262, county: "Dublin")
    client = FakeLogainm.new("dublin" => [ logainm(6, "Dublin", category: "county", county: nil) ])

    story = create_story(passage: create_passage(book:), place_name: "College of Surgeons", place_name_found: true)
    lookup = LookUpPlace.call(story, client:)
    assert_equal [ "found", [ 6 ] ], [ lookup.status, lookup.logainm_ids ]
    assert_equal "OpenStreetMap holds “Royal College of Surgeons in Ireland” (way/1) in County Dublin", lookup.queries.last["via"]
    assert lookup.larger_place?
    assert_match "so the book's county: OpenStreetMap holds", ChoosePlace.call(lookup).reason

    abroad = create_story(passage: create_passage(book:), place_name: "Protestant Church", place_name_found: true, within: "Gibraltar", within_found: true)
    assert_equal "not_found", LookUpPlace.call(abroad, client:).status
  end

  test "tries an old -agh ending as -a" do
    story = create_story(place_name: "Clonsillagh", place_name_found: true)
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("clonsilla" => [ logainm(7, "Clonsilla", county: "Dublin") ]))
    assert_equal [ "found", [ 7 ] ], [ lookup.status, lookup.logainm_ids ]
    assert_equal [ "Clonsillagh", "Clonsilagh", "Clonsilla" ], lookup.queries.map { |query| query["query"] }
  end

  test "tries the old spellings of a sound, two words as one, and an Old Irish spelling as Logainm writes the Irish name" do
    assert_includes LookUpPlace.respellings("Skryne"), "Skreen"
    assert_includes LookUpPlace.respellings("Kilskyre"), "Kilskeer"
    assert_includes LookUpPlace.respellings("Colpe"), "Colp"
    assert_includes LookUpPlace.respellings("Monasterboyce"), "Monasterboice"
    assert_includes LookUpPlace.respellings("Ballimore"), "Ballymore"
    assert_includes LookUpPlace.respellings("Kildalky"), "Kildalkey"
    assert_includes LookUpPlace.respellings("Castlekieran"), "Castlekeeran"
    assert_includes LookUpPlace.respellings("New Grange"), "Newgrange"
    assert_includes LookUpPlace.respellings("Sliabh-na-Caillighe"), "Sliabh na Caillí"

    story = create_story(place_name: "Temair", place_name_found: true)
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("teamhair" => [ logainm(7, "Tara", county: "Meath") ]))

    assert_equal [ 7 ], lookup.logainm_ids
    assert_equal [ "Teamhair", true ], lookup.queries.last.values_at("query", "respelt")
  end

  test "asks for the larger place the book gives as well as the name, and keeps it apart from the candidates" do
    story = create_story(place_name: "Kill", place_name_found: true, within: "Howth", within_found: true)
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("kill" => [ logainm(1, "Kill") ], "howth" => [ logainm(2, "Howth") ]))
    assert_equal [ 1 ], lookup.logainm_ids
    assert_equal({ "query" => "Howth", "count" => 1, "around" => true, "logainm_ids" => [ 2 ] }, lookup.queries.last)
    assert_not lookup.larger_place?

    parish = create_story(place_name: "Kill", place_name_found: true, within: "the parish of Howth", within_found: true)
    asked = LookUpPlace.call(parish, client: FakeLogainm.new("kill" => [ logainm(1, "Kill") ], "howth" => [ logainm(2, "Howth") ])).queries.last
    assert_equal [ "Howth", true ], [ asked["query"], asked["around"] ], "the parish of Howth is asked as Howth"
  end

  test "does not look up a name read from an index" do
    index = create_passage(text: "Kells, founded by Columba, i., 32, 33 ; book of, i., 37, 54; crosses, i., 38 ; synod of, i., 59.")
    story = create_story(passage: index, place_name: "Kells", place_name_found: true)
    assert_equal "in_index", LookUpPlace.call(story, client: FakeLogainm.new({})).status
  end

  test "does not look up a name read from a chapter's contents, and reads prose with dashes" do
    heads = create_passage(text: "A rejoicing household. — Free quarters. — Seditious papers. — Skirmish at Narraghmore. — " \
                                 "The rebels enter Ballitore. — Murder of Richard Yeates of Moone. — Skirmish on the bog-road.")
    story = create_story(passage: heads, place_name: "Ballitore", place_name_found: true)
    assert_equal "in_index", LookUpPlace.call(story, client: FakeLogainm.new({})).status

    prose = create_passage(text: ("The rebels entered Ballitore at noon — my father was from home — and took the horses " \
                                  "from the stable, and the bread from the oven, and went on towards Narraghmore. " * 2) +
                                 "We heard the drums from the bog-road until night fell, and slept little. " * 10)
    assert_not prose.index?, "a dash or two in a passage of prose"
  end

  test "does not look up a line of a register, and looks up a story with a day and a number" do
    [ "13. Skreen, none.", "Nov. 1. Skreene (Rev. Christopher Byrne), 6. — On the example of the saints.", "28. Drumcondra, 35 confirmed." ].each do |line|
      story = create_story(quote: line, place_name: "Skreen", place_name_found: true)
      assert_equal "in_register", LookUpPlace.call(story, client: FakeLogainm.new({})).status, line
    end

    story = create_story(quote: "On the 13th of May, 1641, the castle of Skreen was taken, and 40 men slain.", place_name: "Skreen", place_name_found: true)
    assert_not story.register_line?
  end

  test "does not look up a name the book does not contain" do
    story = create_story(place_name: "Muckross Abbey", place_name_found: false)
    assert_equal "name_not_in_text", LookUpPlace.call(story, client: FakeLogainm.new({})).status
  end

  test "variants" do
    assert_equal [ "The Castle of Trim", "Castle of Trim", "Trim" ], LookUpPlace.variants("The  Castle of Trim")
    assert_equal [ "Lough Leane" ], LookUpPlace.variants("Lough Leane")
    assert_equal [ "St. Patrick's Island", "Saint Patrick's Island", "St. Patrick's", "Saint Patrick's" ], LookUpPlace.variants("St. Patrick's Island")
    assert_equal [ "Donnybrook Fair", "Donnybrook" ], LookUpPlace.variants("Donnybrook Fair")
    assert_equal [ "Lower Dominick Street", "Dominick Street Lower" ], LookUpPlace.variants("Lower Dominick Street")
    assert_equal [ "Co. Louth", "Louth" ], LookUpPlace.variants("Co. Louth")
    assert_equal [ "County of Meath", "Meath" ], LookUpPlace.variants("County of Meath")
  end
end

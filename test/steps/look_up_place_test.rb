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
    assert_equal [ "Sackville Street", "City of Dublin", "Dublin" ], lookup.queries.map { |query| query["query"] }
    assert_equal [ nil, true, true ], lookup.queries.map { |query| query["larger"] }
    assert lookup.larger_place?
  end

  test "does not try a larger place the book does not contain" do
    story = create_story(place_name: "Sackville Street", place_name_found: true, within: "Dublin", within_found: false)
    lookup = LookUpPlace.call(story, client: FakeLogainm.new("dublin" => [ logainm(4, "Dublin") ]))
    assert_equal "not_found", lookup.status
    assert_not lookup.larger_place?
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

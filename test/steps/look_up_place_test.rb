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

  test "does not look up a name the book does not contain" do
    story = create_story(place_name: "Muckross Abbey", place_name_found: false)
    assert_equal "name_not_in_text", LookUpPlace.call(story, client: FakeLogainm.new({})).status
  end

  test "variants" do
    assert_equal [ "The Castle of Trim", "Castle of Trim", "Trim" ], LookUpPlace.variants("The  Castle of Trim")
    assert_equal [ "Lough Leane" ], LookUpPlace.variants("Lough Leane")
  end
end

require "test_helper"

class PinPlaceTest < ActiveSupport::TestCase
  def pin_for(data)
    lookup = lookup_with(create_story(place_name: data.dig("placenames", 0, "wording")), data)
    PinPlace.call(ChoosePlace.call(lookup))
  end

  test "pins a castle as a site and a townland as a townland" do
    assert_equal "site", pin_for(logainm(1, "Ross Castle", category: "castle")).precision
    pin = pin_for(logainm(2, "Muckross", lat: 52.01, lng: -9.5))
    assert_equal [ "townland", 52.01 ], [ pin.precision, pin.latitude.to_f ]
  end

  test "pins a street as a street, not a settlement, and a city in a circle four times a town's" do
    assert_equal "street", pin_for(logainm(6, "Grafton Street", category: "street", lat: 53.34, lng: -6.26)).precision
    assert_equal [ "settlement", 1_200 ], pin_for(logainm(7, "Trim", category: "town")).then { |pin| [ pin.precision, pin.radius ] }
    assert_equal [ "city", 4_000 ], pin_for(logainm(8, "Dublin", category: "city")).then { |pin| [ pin.precision, pin.radius ] }
  end

  test "gives a county or a river no point" do
    assert_not pin_for(logainm(3, "Kerry", category: "county")).pinned?
    assert_not pin_for(logainm(4, "Flesk", category: "river")).pinned?
  end

  test "gives a street whose point is approximate a city's circle: Logainm gives it its city's point" do
    pin = pin_for(logainm(9, "Dolphin's Barn", category: "street", accurate: false, lat: 53.3475, lng: -6.2588))
    assert_equal [ "city", 4_300, true ], [ pin.precision, pin.radius, pin.approximate ], "a city's circle, widened as approximate"
  end

  test "marks an approximate point, and pins nothing without a place" do
    assert pin_for(logainm(5, "Killarney", category: "town", accurate: false)).approximate
    lookup = Lookup.create!(story: create_story, status: "no_name", lookup_version: "test")
    assert_equal "none", PinPlace.call(ChoosePlace.call(lookup)).precision
  end
end

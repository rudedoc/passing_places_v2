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

  test "pins a street as a street, not a settlement" do
    assert_equal "street", pin_for(logainm(6, "Grafton Street", category: "street", lat: 53.34, lng: -6.26)).precision
  end

  test "gives a county or a river no point" do
    assert_not pin_for(logainm(3, "Kerry", category: "county")).pinned?
    assert_not pin_for(logainm(4, "Flesk", category: "river")).pinned?
  end

  test "marks an approximate point, and pins nothing without a place" do
    assert pin_for(logainm(5, "Killarney", category: "town", accurate: false)).approximate
    lookup = Lookup.create!(story: create_story, status: "no_name", lookup_version: "test")
    assert_equal "none", PinPlace.call(ChoosePlace.call(lookup)).precision
  end
end

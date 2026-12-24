require "test_helper"

class PinPlaceTest < ActiveSupport::TestCase
  def pin_for(data)
    book = create_book(counties: [ data.dig("includedIn", 0, "nameEN") ])
    lookup = lookup_with(create_story(passage: create_passage(book:), place_name: data.dig("placenames", 0, "wording")), data)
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

  test "pins a street whose name is no street's as the place it is named after, not a street" do
    santry = pin_for(logainm(16, "Santry Court", category: "street", county: "Dublin", lat: 53.395, lng: -6.243))
    assert_equal [ "feature", 1_500, false ], [ santry.precision, santry.radius, santry.stand_in? ]
    assert_match "named after a place", santry.reason
    assert_equal %w[street street street], [ "Mount Street Upper", "College Green", "Ormond Quay Lower" ].map { |name| pin_for(logainm(17, name, category: "street")).precision }
    assert_equal [ true, true, false ], [ "Abbey-street", "North Strand", "Crinken" ].map { |name| Place.street_name?(name) }
  end

  test "gives a county or a river no point" do
    assert_not pin_for(logainm(3, "Kerry", category: "county")).pinned?
    assert_not pin_for(logainm(4, "Flesk", category: "river")).pinned?
  end

  test "gives a stand-in point the circle of its city, else of a parish: Logainm shares it among their places" do
    stand_in = ->(data, city) { data.merge("geography" => data["geography"].merge("source" => "extrapolation")).tap { |place| place["includedIn"] << { "nameEN" => "Dublin", "category" => { "nameEN" => "city" } } if city } }
    street = pin_for(stand_in.(logainm(9, "Dolphin's Barn", category: "street", county: "Dublin", accurate: false, lat: 53.3475, lng: -6.2588), true))
    assert_equal [ "city", 4_700, true ], [ street.precision, street.radius, street.approximate ], "a city's circle, widened as approximate"
    assert street.stand_in?
    townland = pin_for(stand_in.(logainm(10, "Portobello", county: "Dublin", accurate: false, lat: 53.33, lng: -6.26), false))
    assert_equal [ "parish", 3_700 ], [ townland.precision, townland.radius ]
    assert_equal [ "settlement", false ], pin_for(stand_in.(logainm(11, "Rush", category: "town", accurate: false), false)).then { [ _1.precision, _1.stand_in? ] }
  end

  test "widens a point to the nearest kilometre by 700 m, a site's by 300 m; a street's circle is 300 m, a townland's 1,000 m" do
    assert_equal 1_900, pin_for(logainm(12, "Tallaght", category: "town", accurate: false)).radius
    assert_equal 300, pin_for(logainm(13, "Powerscourt Waterfall", category: "waterfall", accurate: false)).radius
    assert_equal [ 300, 1_000 ], [ pin_for(logainm(14, "Grafton Street", category: "street")).radius, pin_for(logainm(15, "Mellifont")).radius ]
  end

  test "marks an approximate point, and pins nothing without a place" do
    assert pin_for(logainm(5, "Killarney", category: "town", accurate: false)).approximate
    lookup = Lookup.create!(story: create_story, status: "no_name", lookup_version: "test")
    assert_equal "none", PinPlace.call(ChoosePlace.call(lookup)).precision
  end
end

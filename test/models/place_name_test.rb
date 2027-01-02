require "test_helper"

# A place's name as it is said in a sentence.
class PlaceNameTest < ActiveSupport::TestCase
  test "has its the, in small letters, where it is said with one" do
    { "Hill of Tara" => "the Hill of Tara", "The Mansion House" => "the Mansion House", "Custom House" => "the Custom House", "street of the Theng-mote" => "the street of the Theng-mote",
      "the castle" => "the castle", "Bective Abbey" => "Bective Abbey", "Hillsborough" => "Hillsborough", "Wardenstown" => "Wardenstown" }.each { |name, said| assert_equal said, PlaceName.the(name) }
  end

  test "is without a record's notes, and a landmark's without where it is" do
    { "Castle Eve (ruins)" => "Castle Eve", "St. Patrick's Cathedral;St Patrick's Cathedral" => "St. Patrick's Cathedral", "Hill of Ward, Tlachtgha" => "Hill of Ward, Tlachtgha" }
      .each { |name, said| assert_equal said, PlaceName.plain(name) }
    assert_equal [ "Kilkenny Castle", "the Four Courts", "the church" ],
                 [ Landmark.new(name: "Kilkenny Castle, Kilkenny City"), Landmark.new(name: "Four Courts"), Landmark.new(name: "St Mary's", rule: "only_one", kind: "church") ].map(&:label)
  end
end

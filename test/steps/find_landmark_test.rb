require "test_helper"

class FindLandmarkTest < ActiveSupport::TestCase
  TRIM = [ 53.555, -6.791 ].freeze

  # A story pinned at Trim (a town: a 1,200 m circle), with the book's words for where.
  def pin_at(words, category: "town", name: "Trim", found: true, lat: TRIM[0], lng: TRIM[1])
    story = create_story(place_name: name, place_name_found: true, place_words: words, place_words_found: found)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(1, name, category:, county: "Meath", lat:, lng:))))
  end

  def smr(ref, kind, metres_north, name: nil, townland: "TRIM", east: 0)
    Monument.create!(source: "smr", ref:, kind:, name:, townland:, county: "MEATH", url: "https://example.ie/#{ref}",
                     latitude: TRIM[0] + metres_north / 111_320.0, longitude: TRIM[1] + east / 66_000.0)
  end

  def osm(id, kind, metres_north, name: nil, tags: {})
    OsmFeature.create!(osm_type: "way", osm_id: id, kind:, name:, tags:, latitude: TRIM[0] + metres_north / 111_320.0, longitude: TRIM[1])
  end

  test "the landmark the book's words name, at the SMR's point, though other castles stand in the town" do
    smr("ME036-048004-", "Castle - Anglo-Norman masonry castle", 400, name: "Trim Castle")
    osm(1, "historic:yes", 402, name: "Trim Castle Keep")
    smr("ME036-048010-", "Castle - tower house", 900)
    osm(2, "historic:castle", 700, name: "Talbot Castle")

    landmark = FindLandmark.call(pin_at("in his own Castle of Trim"))
    assert_equal [ "found", "named", "castle", "Trim Castle", "smr", "ME036-048004-", 400 ],
                 [ landmark.outcome, landmark.rule, landmark.kind, landmark.name, landmark.source, landmark.ref, landmark.metres ]
    assert_equal 4, landmark.considered.size
    assert_equal landmark, Story.last.spot
    assert_equal "site", Story.last.spot.precision
  end

  test "the only one of its kind, its records within 150 m one site; several sites leave the story at its pin" do
    smr("DU014-066017-", "Graveyard", 200)
    osm(3, "burial", 260, name: "Saint Canice's Graveyard")
    landmark = FindLandmark.call(pin_at("in the churchyard"))
    assert_equal [ "found", "only_one", "Saint Canice's Graveyard", "DU014-066017-" ], [ landmark.outcome, landmark.rule, landmark.name, landmark.ref ]

    smr("DU014-066099-", "Burial ground", 900)
    landmark = FindLandmark.call(pin_at("in the churchyard"))
    assert_equal "several", landmark.outcome
    assert_match "2 churchyards stand within 1200 m of Trim's point", landmark.reason
    assert_kind_of Pin, Story.last.spot
  end

  test "none recorded, no landmark named, words not found in the book, and pins too wide or already a site" do
    assert_equal "none", FindLandmark.call(pin_at("at the bridge")).outcome
    assert_equal "unnamed", FindLandmark.call(pin_at("in the town")).outcome
    assert_equal "unnamed", FindLandmark.call(pin_at("at the castle", found: false)).outcome, "unfound words are not read"
    assert_equal "unnamed", FindLandmark.call(pin_at("the cross streets between them")).outcome
    assert_equal "skipped", FindLandmark.call(pin_at("at the castle", category: "barony")).outcome
    assert_equal "skipped", FindLandmark.call(pin_at("at the castle", category: "castle")).outcome
    assert_equal "skipped", FindLandmark.call(pin_at("at the castle", category: "county")).outcome
  end

  test "a townland's own records count beyond its circle, moved objects do not, and modern churches only without old ones" do
    smr("LH023-007002-", "Religious house - Cistercian monks", 2_000, name: "Mellifont Abbey", townland: "MELLIFONT")
    smr("LH023-007099-", "Religious house - Cistercian monks", 300, townland: "OTHER")
    landmark = FindLandmark.call(pin_at("at the monastery of Mellifont", category: "townland", name: "Mellifont"))
    assert_equal [ "found", "named", "Mellifont Abbey" ], [ landmark.outcome, landmark.rule, landmark.name ]

    smr("ME036-050001-", "Cross - High cross (present location)", 100)
    assert_equal "none", FindLandmark.call(pin_at("by the high cross")).outcome

    osm(4, "worship", 100, name: "St Patrick's Church", tags: { "religion" => "christian" })
    osm(5, "worship", 900, name: "Church of the Holy Name", tags: { "religion" => "christian" })
    assert_equal "several", FindLandmark.call(pin_at("in the church of Trim")).outcome
    osm(6, "historic:church", 950, name: "Yellow Steeple")
    osm(7, "worship", 120, name: "Our Lady's Well")
    landmark = FindLandmark.call(pin_at("in the church of Trim"))
    assert_equal [ "found", "Yellow Steeple" ], [ landmark.outcome, landmark.name ], "old before modern; a well is no church"
  end

  test "a city is looked in across its wider circle" do
    osm(10, "historic:castle", 2_900, name: "Dublin Castle")
    smr("DU018-020001-", "Castle - tower house", 3_500)
    landmark = FindLandmark.call(pin_at("in Dublin Castle", name: "Dublin Castle", category: "city"))
    assert_equal [ "found", "named", "Dublin Castle", 2_900 ], [ landmark.outcome, landmark.rule, landmark.name, landmark.metres ]
  end

  test "a name spelt two letters apart is the same name" do
    osm(8, "historic:castle", 300, name: "Dunsoughly Castle")
    osm(9, "historic:castle", 1_000, name: "Ward Castle")
    landmark = FindLandmark.call(pin_at("Within the castle walls", name: "Dunsoghly Castle", category: "townland"))
    assert_equal [ "found", "named", "Dunsoughly Castle", "osm", "way/8" ], [ landmark.outcome, landmark.rule, landmark.name, landmark.source, landmark.ref ]
    assert_match "OpenStreetMap", landmark.credit
  end
end

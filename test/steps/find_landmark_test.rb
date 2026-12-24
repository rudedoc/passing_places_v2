require "test_helper"

class FindLandmarkTest < ActiveSupport::TestCase
  TRIM = [ 53.555, -6.791 ].freeze

  # A story pinned at Trim (a town: a 1,200 m circle), with the book's words for where.
  def pin_at(words, category: "town", name: "Trim", found: true, lat: TRIM[0], lng: TRIM[1])
    story = create_story(passage: create_passage(book: create_book(counties: [ "Meath" ])), place_name: name, place_name_found: true, place_words: words, place_words_found: found)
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

  test "not the only church around a street named after a place: the place may stand elsewhere" do
    smr("DU015-029001-", "Church", 800)
    landmark = FindLandmark.call(pin_at("St. Nessan's Church on Ireland's Eye", category: "street", name: "Saint Nessan's"))
    assert_equal [ "feature", "none" ], [ landmark.pin.precision, landmark.outcome ]
    assert_match "a street named after a place", landmark.reason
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
    county = FindLandmark.call(pin_at("at the castle", category: "county"))
    assert_equal [ "none", "No building or street named “Trim” is recorded in County Trim." ], [ county.outcome, county.reason ], "a county is looked in by name only"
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
    smr("ME036-048030-", "Church", 950)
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

  # A story placed only in County Dublin, under the book's own name for where.
  def in_dublin(name)
    story = create_story(place_name: name, place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(20, "Dublin", category: "county", county: nil, lat: 53.4, lng: -6.3))))
  end

  def dublin(id, kind, name, metres_north: 0, tags: {})
    OsmFeature.create!(osm_type: "way", osm_id: id, kind:, name:, tags:, county: "Dublin", latitude: 53.3498 + metres_north / 111_320.0, longitude: -6.2603)
  end

  test "a building the book names, in the county: by its name, an old name or its initials, the old preferred" do
    dublin(30, "heritage", "General Post Office", tags: { "heritage" => "4" })
    dublin(31, "named:amenity:post_office", "Garristown Post Office", metres_north: 20_000)
    dublin(32, "named:amenity:university", "Royal College of Surgeons in Ireland", metres_north: -1_200)
    dublin(33, "heritage", "Dublin City Hall", metres_north: -800, tags: { "heritage" => "4", "old_name" => "Royal Exchange" })
    dublin(34, "named:building", "The Hibernian", metres_north: -900)

    gpo = FindLandmark.call(in_dublin("G.P.O."))
    assert_equal [ "found", "name", "building", "General Post Office", "way/30", nil, "site" ], [ gpo.outcome, gpo.rule, gpo.kind, gpo.name, gpo.ref, gpo.metres, gpo.precision ]
    assert_match "the book's “G.P.O.” is its initials", gpo.reason
    assert_equal gpo, Story.last.spot
    assert_includes Story.published, Story.last

    assert_equal "Royal College of Surgeons in Ireland", FindLandmark.call(in_dublin("College of Surgeons")).name
    exchange = FindLandmark.call(in_dublin("Exchange"))
    assert_equal [ "Royal Exchange", "way/33" ], [ exchange.name, exchange.ref ]
    assert_match "(now Dublin City Hall)", exchange.reason
    assert_equal [ "none", nil ], FindLandmark.call(in_dublin("Royal Hibernian Hotel")).then { |landmark| [ landmark.outcome, landmark.name ] }, "The Hibernian is not the hotel"
    dublin(35, "named:building", "Castle Yard", metres_north: -10_000, tags: { "building" => "retail" })
    assert_equal "none", FindLandmark.call(in_dublin("Lower Castle Yard")).outcome, "a one-word name counts in a county only for an old record"
    dublin(36, "ruins", "Delville", metres_north: 5_000, tags: { "building" => "ruins" })
    assert_equal "none", FindLandmark.call(in_dublin("Delville")).outcome, "nor is a ruin with a name an old record"
    assert_not_includes Story.published, Story.last
  end

  test "a shop or pub in by its name counts only if old, and a record named only by what it is names nothing" do
    dublin(50, "named:building", "Crows Nest", tags: { "shop" => "hairdresser", "building" => "retail" })
    assert_equal "none", FindLandmark.call(in_dublin("Crow's Nest")).outcome, "a barber's is not the Dublin Society's house"
    dublin(51, "named:building", "J.R. Mahon's", metres_north: 300, tags: { "amenity" => "bar", "old_name" => "J.W. Sweetman" })
    assert_equal [ "found", "J.W. Sweetman" ], FindLandmark.call(in_dublin("Sweetman's")).then { |landmark| [ landmark.outcome, landmark.name ] }
    dublin(53, "named:amenity:post_box", "Lower Abbey Street", metres_north: 600, tags: { "amenity" => "post_box" })
    dublin(54, "named:tourism:artwork", "On the Street", metres_north: 2_000, tags: { "tourism" => "artwork" })
    story = create_story(place_name: "Abbey-street", place_name_found: true)
    abbey = FindLandmark.call(PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(21, "Dublin", category: "city", county: "Dublin", lat: 53.3498, lng: -6.2603)))))
    assert_equal [ "found", "street", "Abbey-street", 300, "way/53" ], [ abbey.outcome, abbey.kind, abbey.name, abbey.radius, abbey.ref ],
                 "a post box named for its street marks a stretch of it, and a mural “On the Street” is not Abbey Street"
    dublin(55, "named:amenity:post_box", "Ballast Office", metres_north: -2_000, tags: { "amenity" => "post_box" })
    assert_equal "none", FindLandmark.call(in_dublin("Ballast Office")).outcome, "nor is a post box ever a building"
    dublin(52, "heritage", "Hospital 1", metres_north: -600, tags: { "heritage" => "4", "building" => "hospital" })
    assert_equal "none", FindLandmark.call(in_dublin("Royal Hospital")).outcome
  end

  test "a kind the book's words go from is not where the story is" do
    smr("ME036-048020-", "Church", 300)
    assert_equal "found", FindLandmark.call(pin_at("at the church")).outcome
    assert_equal "unnamed", FindLandmark.call(pin_at("conducted him from church to the Market House, there to pay homage")).outcome
    assert_equal "unnamed", FindLandmark.call(pin_at("a mile from the old church")).outcome
    assert_equal "unnamed", FindLandmark.call(pin_at("at the rere of whose house in Church-street was the printing-office")).outcome, "a street's name is no landmark"
  end

  test "the only one of its kind is not taken when only OpenStreetMap has it, the words put the story near it, say chapel, or the pin is the larger place" do
    osm(12, "historic:church", 300, name: "St Patrick's")
    landmark = FindLandmark.call(pin_at("at the church"))
    assert_equal "none", landmark.outcome
    assert_match "only OpenStreetMap records it", landmark.reason

    smr("ME036-048021-", "Church", 300)
    assert_equal "found", FindLandmark.call(pin_at("at the church")).outcome
    near = FindLandmark.call(pin_at("in a small house past the chapel"))
    assert_equal [ "none", "chapel" ], [ near.outcome, near.words[/chapel/] ]
    assert_match "near the church, not at it", near.reason
    chapel = FindLandmark.call(pin_at("in the new chapel"))
    assert_equal "none", chapel.outcome
    assert_match "the place's own chapel", chapel.reason
    assert_equal "none", FindLandmark.call(pin_at("buried in the chapel of Trim")).outcome
    assert_equal "found", FindLandmark.call(pin_at("the chapel of St. Catherine")).outcome

    story = create_story(place_name: "Killsantan", place_name_found: true, place_words: "the ruined church of Killsantan", place_words_found: true,
                         within: "Trim", within_found: true)
    Place.record!(logainm(1, "Trim", category: "town", county: "Meath", lat: TRIM[0], lng: TRIM[1]))
    lookup = Lookup.create!(story:, status: "found", logainm_ids: [ 1 ], lookup_version: "test",
                            queries: [ { "query" => "Killsantan", "count" => 0 }, { "query" => "Trim", "count" => 1, "larger" => true } ])
    larger = FindLandmark.call(PinPlace.call(Choice.create!(lookup:, logainm_id: 1, rule: "type", reason: "test", choose_version: "test")))
    assert_match "pinned at the larger place", larger.reason
  end

  test "a church named only by the town is its old church, not the chapel of the town the book names" do
    smr("ME036-048099-", "Church", 300, name: "Trim Church (ruins)")
    chapel = FindLandmark.call(pin_at("at the opening of the new chapel of Trim"))
    assert_equal "none", chapel.outcome
    assert_match "the place's own chapel", chapel.reason
    assert_equal [ "found", "named" ], FindLandmark.call(pin_at("in the old church of Trim")).then { [ _1.outcome, _1.rule ] }
  end

  test "a burial ground is no church by its name" do
    osm(13, "burial", 300, name: "St Patrick's Cathedral Cemetery")
    assert_equal "none", FindLandmark.call(pin_at("buried in the cathedral")).outcome
  end

  test "a renamed street's stretches are one street, in a circle holding them all" do
    dublin(40, "named:street", "O'Connell Street Lower", tags: { "old_name" => "Lower Sackville Street" })
    dublin(41, "named:street", "O'Connell Street Lower", metres_north: 120, tags: { "old_name" => "Lower Sackville Street" })
    dublin(42, "named:street", "O'Connell Street Upper", metres_north: 240, tags: { "old_name:1750-1921" => "Upper Sackville Street" })
    dublin(43, "named:street", "Sackville Place", metres_north: 60, tags: { "old_name" => "Tuckers Lane" })

    street = FindLandmark.call(in_dublin("Sackville Street"))
    assert_equal [ "found", "street", "Sackville Street", "way/41", "street" ], [ street.outcome, street.kind, street.name, street.ref, street.precision ]
    assert_equal 120 + Pin::DOUBT["street"], street.radius
    assert_match "On Sackville Street (now O'Connell Street Lower and O'Connell Street Upper)", street.reason
  end

  test "a name spelt a letter apart is the same name, but not one alike only in its first letters" do
    osm(8, "historic:castle", 300, name: "Dunsoughly Castle")
    osm(9, "historic:castle", 1_000, name: "Ward Castle")
    landmark = FindLandmark.call(pin_at("Within the castle walls", name: "Dunsoghly Castle", category: "townland"))
    assert_equal [ "found", "named", "Dunsoughly Castle", "osm", "way/8" ], [ landmark.outcome, landmark.rule, landmark.name, landmark.source, landmark.ref ]
    assert_match "OpenStreetMap", landmark.credit

    osm(10, "historic:castle", 600, name: "Ballyteague Castle")
    assert_equal "several", FindLandmark.call(pin_at("at Ballysonan Castle", name: "Ballysonan")).outcome, "Ballyteague Castle is not Ballysonan's"
    assert LandmarkName.same_word?("bulloch", "bullock")
    assert_not LandmarkName.same_word?("curragh", "currans")
    assert_not LandmarkName.same_word?("peters", "peterson")
  end
end

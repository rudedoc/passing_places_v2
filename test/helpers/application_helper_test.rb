require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  TRIM = [ 53.555, -6.791 ].freeze

  def placed(story, *places)
    pin = PinPlace.call(ChoosePlace.call(lookup_with(story, *places)))
    FindLandmark.call(pin)
    story.reload
  end

  def church(ref, metres_north, name: nil)
    Monument.create!(source: "smr", ref:, kind: "Church", name:, townland: "TRIM", county: "MEATH", url: "https://example.ie/#{ref}",
                     latitude: TRIM[0] + metres_north / 111_320.0, longitude: TRIM[1])
  end

  def trim = logainm(1, "Trim", category: "town", county: "Meath", lat: TRIM[0], lng: TRIM[1])

  test "a stand-in point: the place's own words for where, and the circle of its parish" do
    data = logainm(1, "Portobello", county: "Dublin", accurate: false, lat: 53.33, lng: -6.26)
    story = placed(create_story(passage: create_passage(book: create_book(counties: [ "Dublin" ])), place_name: "Portobello"), data.merge("geography" => data["geography"].merge("source" => "extrapolation")))
    assert_equal "Somewhere in the townland of Portobello", where_words(story, link: false).to_s
    assert_match "a stand-in, shared with other places of its parish, so the map shows the parish's circle", mark_note(story.spot)
  end

  test "the larger place: the book's own name, and the larger place's circle" do
    story = create_story(place_name: "Mount Venus", within: "Trim", within_found: true, place_words: "at Mount Venus near Trim", place_words_found: true)
    Place.record!(trim)
    lookup = Lookup.create!(story:, status: "found", logainm_ids: [ 1 ], lookup_version: "test",
                            queries: [ { "query" => "Mount Venus", "count" => 0 }, { "query" => "Trim", "count" => 1, "larger" => true } ])
    PinPlace.call(ChoosePlace.call(lookup))
    assert_match "The book names “Mount Venus”, which Logainm does not have, so the map shows Trim, the larger place the book gives", mark_note(story.reload.spot)
  end

  test "a kind the book's words speak of, recorded several times; the only one, unnamed by the book" do
    church("ME036-1", 100)
    church("ME036-2", 900)
    several = placed(create_story(place_name: "Trim", place_words: "at the church", place_words_found: true), trim)
    assert_match "The book speaks of a church here, but several are recorded, so the map shows the town", mark_note(several.spot)

    Monument.where(ref: "ME036-2").delete_all
    church("ME036-3", 120, name: "St Mary's")
    only = placed(create_story(place_name: "Trim", place_words: "at the church", place_words_found: true), trim)
    assert_equal [ "the church", "At the church in Trim" ], [ only.spot.label, where_words(only, link: false).to_s ]
    assert_match "The dot marks the only church recorded here: the book speaks of the church and does not name it", mark_note(only.spot)
  end

  test "a landmark named as its place is, named once; one on a street by its number; and a the where it is said" do
    story = placed(create_story(place_name: "Trim"), trim)
    said = lambda do |name, place, radius: 0, category: "town"|
      story.choice.place.define_singleton_method(:name) { place }
      story.choice.place.define_singleton_method(:category) { category }
      landmark = Landmark.new(name:, rule: "name", kind: "castle", radius:)
      story.define_singleton_method(:spot) { landmark }
      where_words(story, link: false).to_s
    end
    assert_equal "At Athlumney Castle", said["Athlumney Castle", "Athlumney Castle"]
    assert_equal "At the Hill of Tara in Tara", said["Hill of Tara", "Tara"]
    assert_equal "At Newtown Abbey in the Ward", said["Newtown Abbey", "The Ward"]
    assert_equal [ "At 64 Eccles Street in County Dublin", "On the Coombe in County Dublin" ],
                 [ "64 Eccles Street", "Coombe" ].map { |name| said[name, "Dublin", radius: 90, category: "county"] }
    assert_match %r{\AAt the Hill of Tara in <a [^>]+>Tara</a>\z}, where_words(story.tap { said["Hill of Tara", "Tara"] })
  end

  test "says where the larger place comes from: the passage, its heading, or the book's title" do
    passage = create_passage(text: "Long ago near Trim the friars kept a yew tree.", chapter: "MEATH")
    assert_equal "It puts the story in Trim.", within_note(create_story(passage:, within: "Trim", within_found: true))
    assert_equal "The heading over the passage puts it in Meath.", within_note(create_story(passage:, within: "Meath", within_found: true))
    assert_equal "The book's title puts it in Kerry.", within_note(create_story(passage:, within: "Kerry", within_found: true))
  end
end

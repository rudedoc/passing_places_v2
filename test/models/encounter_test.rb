require "test_helper"

# What the phone is told at a point: the tightest mark within reach, then the nearest, not
# behind a moving traveller; never a story told on the journey, nor one of a place told of,
# nor of a place of the same name near it; or why it is quiet.
class EncounterTest < ActiveSupport::TestCase
  setup do
    @book = create_book(title: "Killarney Legends", author: "T. Crofton Croker", published_year: 1825, counties: [ "Kerry" ])
    @east = placed("The yew of Muckross", logainm(1, "Muckross", lat: 52.0, lng: -9.48))  # 1.4 km east, a townland 1 km wide
    @west = placed("The bells of Ross", logainm(2, "Ross", lat: 52.0, lng: -9.53))        # 2 km west
    @far = placed("A far tale", logainm(3, "Cloon", lat: 52.1, lng: -9.5))                # 11 km north
    @parish = placed("The fair of Killarney", logainm(4, "Killarney", category: "civil parish", lat: 52.0, lng: -9.5)) # all around, 3 km wide
  end

  def placed(title, place)
    name = place["placenames"][0]["wording"]
    passage = create_passage(book: @book, text: "Long ago the friars at #{name} kept a yew that no one dared to cut. It stands yet.")
    story = create_story(passage:, title:, summary: "Monks guarded an old tree there.", quote: "the friars at #{name} kept a yew",
                         place_name: name, place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(story, place)))
    story
  end

  def at(latitude: 52.0, longitude: -9.5, **options) = Encounter.new(latitude:, longitude:, accuracy: 10, **options)

  test "tells the tightest mark in reach before a wider one it is nearer, not one behind, where it is and then the book's words" do
    encounter = at(speed: 20, course: 90)
    decision = encounter.decide
    assert_equal @east, decision.story
    assert_equal [ "Ahead,", "ahead" ], [ decision.lead_in, decision.relation ]
    assert_equal "Ahead, somewhere in the townland of Muckross. Monks guarded an old tree there. " \
                 "From Killarney Legends, by T. Crofton Croker, published in 1825: “Long ago the friars at Muckross kept a yew that no one dared to cut.”", decision.text
    assert_equal [ @east, @west, @parish ], encounter.candidates.map(&:story), "a story out of reach is no candidate"
    assert_equal [ nil, "behind", nil ], encounter.candidates.map(&:why_not)
  end

  test "tells a good story before a dry record whatever its mark, and one that is not a story only when nothing else is in reach" do
    rate = ->(story, band) { Rating.create!(story:, band:, outcome: "rated", reason: "x", rate_version: "test") }
    rate.(@east, 2)
    rate.(@parish, 4)
    assert_equal [ @parish, @west, @east ], at(speed: 20, course: 90).candidates.map(&:story), "a good story, then one not yet rated, then a dry record"
    assert_equal @parish, at(speed: 20, course: 90).decide.story

    @parish.rating.update!(band: 1)
    @east.rating.update!(band: 1)
    assert_equal [ @west, @east, @parish ], at.candidates.map(&:story), "not a story last; of those, the tightest mark"
    journey = Journey.new(client_id: SecureRandom.uuid, started_at: Time.current, story_ids: [ @west.id ])
    assert_equal @east, at(journey:).decide.story, "told when nothing else is in reach"
  end

  test "has no ahead or behind for a traveller standing still, and is around here inside a mark" do
    assert_equal [ nil, nil, nil ], at.candidates.map(&:why_not)
    decision = at(longitude: -9.48).decide
    assert_equal [ @east, "here" ], [ decision.story, decision.relation ]
    assert decision.text.start_with?("Around here, somewhere in the townland of Muckross.")
  end

  test "never tells a story twice on a journey, nor one of a place told of, nor of a place of its name near one" do
    again = placed("The friars of Muckross", logainm(1, "Muckross", lat: 52.0, lng: -9.48))
    namesake = placed("Muckross village", logainm(5, "Muckross", category: "town", lat: 52.0, lng: -9.49))
    journey = Journey.new(client_id: SecureRandom.uuid, started_at: Time.current, story_ids: [ @east.id ])
    encounter = at(speed: 20, course: 90, journey:)
    assert_equal({ @east => "told on this journey", again => "its place told of on this journey",
                   namesake => "a place of its name told of on this journey", @west => "behind", @parish => nil },
                 encounter.candidates.to_h { |candidate| [ candidate.story, candidate.why_not ] })
    assert_equal @parish, encounter.decide.story
  end

  test "a place of a told place's name is another place when it is far from it" do
    cloon = placed("The well of Cloon", logainm(6, "Cloon", lat: 52.0, lng: -9.49))
    journey = Journey.new(client_id: SecureRandom.uuid, started_at: Time.current, story_ids: [ @far.id ])
    candidate = at(journey:).candidates.find { |each| each.story == cloon }
    assert_nil candidate.why_not, "Cloon 11 km away is not this Cloon"
  end

  test "does not tell a story the phone cannot say" do
    @east.passage.update!(text: "Long ago the friars at Muckross kept a yew that tlie people dared not cut.")
    @east.update!(quote: "the friars at Muckross kept a yew")
    assert_equal "a word the dictionary does not know (tlie)", at(speed: 20, course: 90).candidates.first.why_not
    assert_equal @parish, at(speed: 20, course: 90).decide.story
  end

  test "is quiet for a stale or unsteady position, and for a while after a story" do
    assert_equal "stale_fix", at(measured_at: 1.minute.ago).decide.reason
    assert_equal "poor_accuracy", Encounter.new(latitude: 52.0, longitude: -9.5, accuracy: 250).decide.reason
    journey = Journey.new(client_id: SecureRandom.uuid, started_at: Time.current, quiet_until: 10.seconds.from_now)
    assert_equal "minimum_start_gap", at(journey:).decide.reason
    assert_in_delta 45 + 4, Encounter.quiet_after("ten words " * 5, now: Time.current) - Time.current, 0.01
  end
end

require "test_helper"

# What the phone is told at a point: the nearest story within reach, not behind a moving
# traveller, never one told on the journey nor one of a place told of; or why it is quiet.
class EncounterTest < ActiveSupport::TestCase
  setup do
    @book = create_book(title: "Killarney Legends", author: "T. Crofton Croker", published_year: 1825, counties: [ "Kerry" ])
    @east = placed("The yew of Muckross", logainm(1, "Muckross", lat: 52.0, lng: -9.48)) # 1.4 km east, a townland 1 km wide
    @west = placed("The bells of Ross", logainm(2, "Ross", lat: 52.0, lng: -9.53))       # 2 km west
    @far = placed("A far tale", logainm(3, "Cloon", lat: 52.1, lng: -9.5))               # 11 km north
  end

  def placed(title, place)
    story = create_story(passage: create_passage(book: @book), title:, summary: "#{title} is told.", quote: "the words of #{title}",
                         place_name: place["placenames"][0]["wording"], place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(story, place)))
    story
  end

  def at(latitude: 52.0, longitude: -9.5, **options) = Encounter.new(latitude:, longitude:, accuracy: 10, **options)

  test "tells the nearest story ahead of a moving traveller, where it is and then the summary and the book's words" do
    encounter = at(speed: 20, course: 90)
    decision = encounter.decide
    assert_equal @east, decision.story
    assert_equal [ "Ahead,", "ahead" ], [ decision.lead_in, decision.relation ]
    assert_equal "Ahead, somewhere in the townland of Muckross. The yew of Muckross is told. " \
                 "As T. Crofton Croker wrote in 1825: “the words of The yew of Muckross”", decision.text
    assert_equal [ @east, @west ], encounter.candidates.map(&:story), "a story out of reach is no candidate"
    assert_equal "behind", encounter.candidates.last.why_not
  end

  test "has no ahead or behind for a traveller standing still, and is around here inside a mark" do
    assert_equal [ nil, nil ], at.candidates.map(&:why_not)
    decision = at(longitude: -9.48).decide
    assert_equal [ @east, "here" ], [ decision.story, decision.relation ]
    assert decision.text.start_with?("Around here, somewhere in the townland of Muckross.")
  end

  test "never tells a story twice on a journey, nor one of a place already told of" do
    again = placed("The friars of Muckross", logainm(1, "Muckross", lat: 52.0, lng: -9.48))
    journey = Journey.new(client_id: SecureRandom.uuid, started_at: Time.current, story_ids: [ @east.id ])
    encounter = at(speed: 20, course: 90, journey:)
    assert_equal "nothing_nearby", encounter.decide.reason
    assert_equal({ @east => "told on this journey", again => "its place told of on this journey", @west => "behind" },
                 encounter.candidates.to_h { |candidate| [ candidate.story, candidate.why_not ] })
  end

  test "is quiet for a stale or unsteady position, and for a while after a story" do
    assert_equal "stale_fix", at(measured_at: 1.minute.ago).decide.reason
    assert_equal "poor_accuracy", Encounter.new(latitude: 52.0, longitude: -9.5, accuracy: 250).decide.reason
    journey = Journey.new(client_id: SecureRandom.uuid, started_at: Time.current, quiet_until: 10.seconds.from_now)
    assert_equal "minimum_start_gap", at(journey:).decide.reason
    assert_in_delta 45 + 4, Encounter.quiet_after("ten words " * 5, now: Time.current) - Time.current, 0.01
  end
end

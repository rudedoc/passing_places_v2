require "test_helper"

# What the phone is told at a point: the longest story within reach, the tightest mark, then the nearest, not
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

  WARNING = "for one of them had said that whoever took a branch of it home would be dead before the year was out"

  def placed(title, place, more: ", #{WARNING}")
    name = place["placenames"][0]["wording"]
    passage = create_passage(book: @book, text: "Long ago the friars at #{name} kept a yew that no one dared to cut#{more}. It stands yet.")
    story = create_story(passage:, title:, summary: "Monks guarded an old tree there.", quote: "the friars at #{name} kept a yew",
                         place_name: name, place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(story, place)))
    rate(story)
  end

  def at(latitude: 52.0, longitude: -9.5, **options) = Encounter.new(latitude:, longitude:, accuracy: 10, **options)

  test "tells the tightest mark in reach before a wider one it is nearer, not one behind, where it is and then the book's words" do
    encounter = at(speed: 20, course: 90)
    decision = encounter.decide
    assert_equal @east, decision.story
    assert_equal "ahead", decision.relation
    assert_equal "Somewhere in the townland of Muckross. Monks guarded an old tree there. " \
                 "From Killarney Legends, by T. Crofton Croker, published in 1825: “Long ago the friars at Muckross kept a yew that no one dared to cut, #{WARNING}.”", decision.text
    assert_equal [ @east, @west, @parish ], encounter.candidates.map(&:story), "a story out of reach is no candidate"
    assert_equal [ nil, "behind", nil ], encounter.candidates.map(&:why_not)
  end

  test "tells a good story before one worth a mention whatever its mark, and never a dry record, even with nothing else in reach" do
    rate(@parish, 4)
    assert_equal [ @parish, @east, @west ], at(speed: 20, course: 90).candidates.map(&:story), "a good story, then the tightest mark"
    assert_equal @parish, at(speed: 20, course: 90).decide.story

    [ @parish, @west ].each { |story| rate(story, 2) }
    rate(@east, 1)
    assert_empty at.candidates
    assert_equal "nothing_nearby", at.decide.reason
  end

  test "tells a longer story before a shorter one as good, by the sentences chosen for it, and never one over in a few seconds" do
    Stretch.create!(story: @parish, outcome: "chosen", reason: "x", stretch_version: "test", first_sentence: 1, last_sentence: 2, starts_at: 0, ends_at: @parish.passage.text.size, words: 120, named: true)
    assert_equal [ @parish, @east, @west ], at(speed: 20, course: 90).candidates.map(&:story), "the longest, then the tightest mark"
    rate(@east, 4)
    assert_equal @east, at(speed: 20, course: 90).candidates.first.story, "a good story is still told before a longer one worth a mention"

    short = placed("The yew of Torc", logainm(9, "Torc", lat: 52.0, lng: -9.49), more: "")
    why = at.candidates.to_h { |candidate| [ candidate.story, candidate.why_not ] }
    assert_equal [ "too short to tell on the road (37 words)", nil ], [ why.fetch(short), why.fetch(@west) ]
  end

  test "has no ahead or behind for a traveller standing still, and is around here inside a mark" do
    assert_equal [ nil, nil, nil ], at.candidates.map(&:why_not)
    decision = at(longitude: -9.48).decide
    assert_equal [ @east, "here" ], [ decision.story, decision.relation ]
    assert_equal at(speed: 20, course: 90).decide.text, decision.text, "the same words wherever the traveller is"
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

  test "does not read out the same words twice, for two stories of a passage at two places" do
    friars = create_story(passage: @east.extraction.passage, title: "The friars at Torc", summary: "Friars kept a yew.", quote: "kept a yew that no one dared to cut",
                          place_name: "Torc", place_name_found: true)
    stands = create_story(passage: @east.extraction.passage, title: "The yew at Dinis", summary: "The yew is there.", quote: "It stands yet",
                          place_name: "Dinis", place_name_found: true)
    { friars => logainm(7, "Torc", lat: 52.0, lng: -9.49), stands => logainm(8, "Dinis", lat: 52.0, lng: -9.49) }.each { |story, place| rate(story) && PinPlace.call(ChoosePlace.call(lookup_with(story, place))) }
    journey = Journey.new(client_id: SecureRandom.uuid, started_at: Time.current, story_ids: [ @east.id ])
    why = at(journey:).candidates.to_h { |candidate| [ candidate.story, candidate.why_not ] }
    assert_equal "its words read out on this journey", why.fetch(friars)
    assert_not_equal "its words read out on this journey", why.fetch(stands), "the next sentence is not the same words"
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

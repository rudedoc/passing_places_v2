require "test_helper"

# The phone's API: a journey is started or picked up, the phone reports where it is and is
# told a story or why it is quiet, and the journey is finished. Where it was is not kept.
class ApiJourneysTest < ActionDispatch::IntegrationTest
  setup do
    book = create_book(title: "Killarney Legends", published_year: 1825, counties: [ "Kerry" ])
    @story = create_story(passage: create_passage(book:), title: "The yew of Muckross", summary: "The friars kept a yew.",
                          quote: "the friars kept a yew tree", place_name: "Muckross", place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(@story, logainm(7, "Muckross", lat: 52.0, lng: -9.48))))
    @id = SecureRandom.uuid
  end

  def json = JSON.parse(response.body)

  def observe(sequence, at: Time.current)
    post observations_api_v1_journey_path(@id), as: :json, params: {
      sequence:, observation: { measured_at: at.iso8601, latitude: 52.0, longitude: -9.5, accuracy_m: 8, speed_mps: 20, course_deg: 90 }
    }
    json
  end

  test "a journey is started once, told a story, kept quiet after it, never told it again, and finished" do
    started = 2.minutes.ago.change(usec: 0)
    2.times do
      post api_v1_journeys_path, as: :json, params: { id: @id, started_at: started.iso8601 }
      assert_equal({ "id" => @id, "status" => "active", "last_sequence" => 0, "stories_told" => 0 }, json)
    end
    assert_equal 1, Journey.count

    told = observe(1)
    assert_equal [ "play", 1 ], told.values_at("action", "sequence")
    story = told["story"]
    assert_equal [ "#{@id}:#{@story.id}", @story.id, "The yew of Muckross", "Muckross, Kerry", "Killarney Legends", 1825 ],
                 story.values_at("id", "story_id", "title", "place", "source", "year")
    assert_equal "Ahead, somewhere in the townland of Muckross. As Killarney Legends has it: " \
                 "“Long ago at Muckross the friars kept a yew tree that no one dared to cut.”", story["text"], "the book's whole sentence, the summary it repeats left out"
    assert_equal({ "claim" => "approximate", "latitude" => 52.0, "longitude" => -9.48, "radius_m" => 1_000 }, story["location"])
    assert_equal [ "Ahead,", "ahead", nil ], story["placing"].values_at("lead_in", "relation", "side")
    assert_equal Digest::SHA256.hexdigest(story["text"]), story["text_sha"]

    assert_equal [ "wait", "minimum_start_gap" ], observe(2).values_at("action", "reason")
    assert_equal [ "wait", "replayed" ], observe(2).values_at("action", "reason"), "a sequence already answered is not asked again"
    travel 2.minutes do
      assert_equal [ "wait", "nothing_nearby" ], observe(3).values_at("action", "reason"), "the one story is told"
    end
    assert_equal [ [ @story.id ], 3 ], Journey.sole.slice(:story_ids, :last_sequence).values

    post finish_api_v1_journey_path(@id), as: :json, params: { reason: "ended" }
    assert_equal [ "finished", 1 ], json.values_at("status", "stories_told")
    assert_equal "ended", Journey.sole.finish_reason
    observe(4)
    assert_response :conflict
    post api_v1_journeys_path, as: :json, params: { id: @id, started_at: started.iso8601 }
    assert_equal "finished", json["status"], "a finished journey cannot be picked up"
  end

  test "an unknown journey is not found, and a bad id or position is refused" do
    observe(1)
    assert_response :not_found
    post api_v1_journeys_path, as: :json, params: { id: "mobile-123", started_at: Time.current.iso8601 }
    assert_response :unprocessable_content
    post api_v1_journeys_path, as: :json, params: { id: @id, started_at: Time.current.iso8601 }
    post observations_api_v1_journey_path(@id), as: :json, params: { sequence: 1, observation: { latitude: "north", longitude: -9.5, measured_at: Time.current.iso8601 } }
    assert_response :unprocessable_content
  end
end

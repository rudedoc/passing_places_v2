require "test_helper"

# The phone's API: a journey is started or picked up, the phone reports where it is and is
# told a story or why it is quiet, and the journey is finished. Where it was is not kept.
class ApiJourneysTest < ActionDispatch::IntegrationTest
  TALE = "Long ago at Muckross the friars kept a yew tree that no one dared to cut, for one of them had said that whoever took a branch of it home would be dead before the year was out, and his own brother had been."

  setup do
    book = create_book(title: "Killarney Legends", published_year: 1825, counties: [ "Kerry" ])
    @story = create_story(passage: create_passage(book:, text: TALE), title: "The yew of Muckross", summary: "The friars kept a yew.",
                          quote: "the friars kept a yew tree", place_name: "Muckross", place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(rate(@story), logainm(7, "Muckross", lat: 52.0, lng: -9.48))))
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
    assert_equal "Somewhere in the townland of Muckross. From Killarney Legends, published in 1825: " \
                 "“#{TALE}”", story["text"], "the book's whole sentence, the summary it repeats left out"
    assert_equal({ "claim" => "approximate", "latitude" => 52.0, "longitude" => -9.48, "radius_m" => 1_000 }, story["location"])
    assert_equal [ nil, "ahead", nil ], story["placing"].values_at("lead_in", "relation", "side")
    assert_equal Digest::SHA256.hexdigest(story["text"]), story["text_sha"]
    assert_equal [ nil, "http://www.example.com/stories/#{@story.id}", "http://www.example.com/places/7", 0 ],
                 story.values_at("author", "story_url", "place_url", "more_here"), "the book has no author here"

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

  test "a story comes with its recording while that is of the words sent, and the quiet lasts as long as it does" do
    telling = Telling.new(@story.reload)
    sha = Recording.sha(Recording.script(telling.text))
    recording = Recording.create!(story: @story, outcome: "recorded", sha:, script: telling.text, seconds: 30.5, reason: "x", record_version: "test")
    post api_v1_journeys_path, as: :json, params: { id: @id, started_at: Time.current.iso8601 }
    freeze_time do
      assert_equal({ "url" => "http://www.example.com/recordings/#{sha}.mp3", "seconds" => 30.5 }, observe(1)["story"]["recording"])
      assert_in_delta 30.5 + Encounter::GAP, Journey.sole.quiet_until - Time.current, 0.01
    end

    recording.update!(sha: Recording.sha("other words"))
    Journey.sole.update!(story_ids: [], quiet_until: nil)
    assert_nil observe(2)["story"].fetch("recording"), "the words have changed: the phone says them itself"
  end

  test "a story comes with its author, its place's Irish name and how many more published stories are of the place, and says none of it" do
    @story.book.update!(author: "T. Crofton Croker")
    2.times do |n|
      other = create_story(passage: @story.passage, title: "Another tale #{n}", place_name: "Muckross", place_name_found: true, quote_found: n.zero?)
      PinPlace.call(ChoosePlace.call(lookup_with(rate(other), logainm(7, "Muckross", lat: 52.0, lng: -9.48))))
    end
    Place.find_by!(logainm_id: 7).update!(name_ga: "Mucros")
    post api_v1_journeys_path, as: :json, params: { id: @id, started_at: Time.current.iso8601 }
    story = observe(1)["story"]
    assert_equal [ "T. Crofton Croker", "Mucros", 1 ], story.values_at("author", "place_ga", "more_here"), "the misquoted one is not published"
    assert_no_match(/Mucros\b/, story["text"])
    get URI(story["place_url"]).path
    assert_equal 1 + story["more_here"], Nokogiri::HTML(response.body).css("a[href^='/stories/']").map { |link| link["href"] }.uniq.size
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

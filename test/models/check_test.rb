require "test_helper"

class CheckTest < ActiveSupport::TestCase
  setup do
    @story = create_story(passage: create_passage(book: create_book(counties: [ "Kerry" ])), place_name: "Muckross")
    ChoosePlace.call(lookup_with(@story, logainm(7, "Muckross")))
  end

  def verdict(**answers) = Check.new(story: @story, is_story: true, **answers).verdict

  test "measures the current choice against the answer" do
    assert_equal "right", verdict(place_answer: "logainm", logainm_id: 7)
    Place.record!(logainm(8, "Killarney", lat: 52.1))
    assert_equal "wrong", verdict(place_answer: "logainm", logainm_id: 8)
    assert_equal "wrong", verdict(place_answer: "nowhere")
    assert_equal "unsure", verdict(place_answer: "unsure")
    assert_equal "not a story", Check.new(story: @story, is_story: false).verdict
  end

  test "a larger place that holds the answer is coarse, and one inside it too precise" do
    parish = logainm(9, "Killarney", category: "civil parish")
    church = logainm(10, "Muckross Abbey").merge("includedIn" => [ { "id" => 7, "nameEN" => "Muckross" } ])
    [ parish, church ].each { |data| Place.record!(data) }
    Place.find_by(logainm_id: 7).update!(raw: logainm(7, "Muckross").merge("includedIn" => [ { "id" => 9, "nameEN" => "Killarney" } ]))

    assert_equal "coarse", verdict(place_answer: "logainm", logainm_id: 10)
    assert_equal "too precise", verdict(place_answer: "logainm", logainm_id: 9)
  end

  test "another place within 3 km is near, and further off wrong" do
    Place.record!(logainm(11, "Muckross House", lat: 52.01, lng: -9.5))
    Place.record!(logainm(12, "Killarney", lat: 52.1, lng: -9.5))

    assert_equal "near", verdict(place_answer: "logainm", logainm_id: 11)
    assert_equal "wrong", verdict(place_answer: "logainm", logainm_id: 12)
  end

  test "a place the steps did not choose was missed, and no place was rightly none" do
    @story.choice.destroy!
    @story.reload
    assert_equal "missed", verdict(place_answer: "logainm", logainm_id: 7)
    assert_equal "missed", verdict(place_answer: "not_in_logainm", holder_logainm_id: 7), "it could have been placed at what holds it"
    assert_equal "rightly none", verdict(place_answer: "abroad")
  end

  test "a place Logainm lacks is scored against the place that holds it" do
    Place.record!(logainm(13, "Killarney", category: "civil parish"))
    Place.find_by(logainm_id: 7).update!(raw: logainm(7, "Muckross").merge("includedIn" => [ { "id" => 13, "nameEN" => "Killarney" } ]))
    Place.record!(logainm(14, "Muckross Lane", category: "street").merge("includedIn" => [ { "id" => 7, "nameEN" => "Muckross" } ]))

    assert_equal "right", verdict(place_answer: "not_in_logainm", holder_logainm_id: 7), "the friary's townland was chosen"
    assert_equal "coarse", verdict(place_answer: "not_in_logainm", holder_logainm_id: 14), "the townland holds the lane that holds the site"
    assert_equal "too precise", verdict(place_answer: "not_in_logainm", holder_logainm_id: 13)
  end

  test "needs an answer, and a Logainm place when it says there is one" do
    assert_not Check.new(story: @story).valid?
    assert_not Check.new(story: @story, is_story: true).valid?
    assert_not Check.new(story: @story, is_story: true, place_answer: "logainm").valid?
    assert_not Check.new(story: @story, is_story: true, place_answer: "not_in_logainm").valid?, "needs the place that holds it"
    assert Check.new(story: @story, is_story: true, place_answer: "not_in_logainm", holder_logainm_id: 7).valid?
    assert Check.new(story: @story, is_story: false).valid?
  end
end

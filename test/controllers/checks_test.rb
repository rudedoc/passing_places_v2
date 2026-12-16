require "test_helper"

# The hand-check: answers saved from a story's page, then the next story.
class ChecksTest < ActionDispatch::IntegrationTest
  setup do
    book = create_book(counties: [ "Kerry" ])
    @first = create_story(passage: create_passage(book:), place_name: "Muckross")
    @second = create_story(passage: @first.passage, place_name: "Lough Leane")
    ChoosePlace.call(lookup_with(@first, logainm(7, "Muckross")))
  end

  teardown { ChecksController.logainm = -> { Logainm.new } }

  test "saves a candidate as the answer and goes to the next unchecked story" do
    patch story_check_path(@first), params: { check: { is_story: "yes", where: "logainm:7", precision: "street" } }

    assert_redirected_to story_path(@second, anchor: "check")
    check = @first.reload.check
    assert_equal [ true, "logainm", 7, "street", "right" ], [ check.is_story, check.place_answer, check.logainm_id, check.precision, check.verdict ]
  end

  test "takes another Logainm place by its link, asking Logainm only for one not cached" do
    ChecksController.logainm = -> { FakeLogainm.new(9 => logainm(9, "Muckross Abbey", lat: 52.1)) }
    patch story_check_path(@first), params: { check: { is_story: "yes", where: "other", other_logainm: "https://www.logainm.ie/9.aspx" } }

    assert_equal "Muckross Abbey", @first.reload.check.place.name
    assert_equal "wrong", @first.check.verdict
  end

  test "saves a place Logainm lacks with the Logainm place that holds it" do
    patch story_check_path(@first), params: { check: { is_story: "yes", where: "not_in_logainm", holder_logainm: "https://www.logainm.ie/7.aspx",
                                                       other_logainm: "9", place_note: "the friary at Muckross" } }

    check = @first.reload.check
    assert_equal [ "not_in_logainm", nil, 7, "right" ], [ check.place_answer, check.logainm_id, check.holder_logainm_id, check.verdict ]
  end

  test "saving an answer Claude gave makes it a person's" do
    Check.create!(story: @first, is_story: true, place_answer: "abroad", answered_by: "claude")
    patch story_check_path(@first), params: { check: { is_story: "yes", where: "abroad" } }

    assert_equal "person", @first.reload.check.answered_by
  end

  test "saves nothing without an answer, and says why" do
    patch story_check_path(@first), params: { check: { is_story: "yes", note: "" } }

    assert_redirected_to story_path(@first, anchor: "check")
    assert_nil @first.reload.check
    assert_match "Place answer needs an answer", flash[:alert]
  end

  test "a place Logainm cannot give is not saved" do
    ChecksController.logainm = -> { FakeLogainm.new({}) }
    patch story_check_path(@first), params: { check: { is_story: "yes", where: "other", other_logainm: "12345" } }

    assert_nil @first.reload.check
    assert_match "Logainm could not give that place", flash[:alert]
  end

  test "lists Claude's unsure answers, and saving one opens the next" do
    Check.create!(story: @first, is_story: true, place_answer: "abroad", answered_by: "claude", note: "Unsure: which town")
    Check.create!(story: @second, is_story: true, place_answer: "abroad", answered_by: "claude", note: "Unsure: which hill")
    get checks_path(show: "unsure")
    assert_includes response.body, "2</b> of Claude's answers are marked unsure"

    patch story_check_path(@first), params: { check: { is_story: "yes", where: "abroad", note: "Unsure: which town" } }
    assert_redirected_to story_path(@second, anchor: "check")
    assert_equal 1, Check.awaiting_review.count
  end

  test "the overview counts the verdicts" do
    Check.create!(story: @first, is_story: true, place_answer: "logainm", logainm_id: 7)
    get checks_path

    assert_response :success
    assert_includes response.body, "1 of 2"
    assert_match(/<b>1<\/b> right/, response.body)
  end
end

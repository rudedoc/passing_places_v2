require "test_helper"

# Thumbs up or down on each placed story, kept with the place it judged.
class ReviewsTest < ActionDispatch::IntegrationTest
  def placed(title, book)
    story = create_story(passage: create_passage(book:), title:, place_name: "Muckross", place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(7, "Muckross"))))
    story
  end

  test "marks a placed story, moves on to the next unmarked, and asks again when a re-run moves it" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    first, second = placed("The yew of Muckross", book), placed("The friars' well", book)
    unplaced = create_story(passage: create_passage(book:), title: "Nowhere much", place_name: nil)

    get admin_reviews_path
    assert_response :success
    assert_includes response.body, "2</b> placed"
    get admin_review_path(first)
    assert_includes response.body, "The yew of Muckross"
    assert_select "a[data-review-target=skip][href=?]", admin_review_path(second), text: "Skip for now"
    get admin_review_path(unplaced)
    assert_response :not_found

    patch admin_review_path(first), params: { verdict: "down" }
    assert_redirected_to admin_review_path(second)
    review = first.reload.review
    assert_equal [ "down", 7, first.pin.precision ], [ review.verdict, review.logainm_id, review.precision ]

    patch admin_review_path(second), params: { verdict: "up" }
    assert_redirected_to admin_reviews_path
    get admin_reviews_path
    assert_includes response.body, "Marked wrong"
    assert_includes response.body, "0</b> to go"

    first.pin.update!(precision: "parish")
    get admin_review_path(first)
    assert_includes response.body, "re-run since, so mark it again"
  end
end

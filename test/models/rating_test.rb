require "test_helper"

# Which ratings let a story on the map: worth a mention or more, or none where the phone
# cannot say it; never a dry record, a list line, or a story not rated yet.
class RatingTest < ActiveSupport::TestCase
  def placed
    story = create_story(passage: create_passage(book: create_book(counties: [ "Kerry" ])), place_name: "Muckross", place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(1, "Muckross"))))
    story
  end

  test "a thin story, or one not rated, waits off the map, where step 10 can still read it" do
    story = placed
    assert_not Story.published.exists?(story.id), "not rated yet"
    { 5 => true, 4 => true, 3 => true, 2 => false, 1 => false, nil => true }.each do |band, shown|
      rate(story, band)
      assert_equal shown, Story.published.exists?(story.id), "band #{band.inspect}"
      assert Story.trusted.exists?(story.id)
    end
    story.rating.update!(outcome: "failed")
    assert_not Story.published.exists?(story.id), "its rating failed"
  end
end

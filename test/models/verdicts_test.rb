require "test_helper"

class VerdictsTest < ActiveSupport::TestCase
  setup { Verdicts.file = Pathname(Dir.mktmpdir).join("verdicts.tsv") }
  teardown { Verdicts.file = nil }

  def placed(data)
    book = create_book(counties: [ data.dig("includedIn", 0, "nameEN") ])
    story = create_story(passage: create_passage(book:), place_name: data.dig("placenames", 0, "wording"))
    PinPlace.call(ChoosePlace.call(lookup_with(story, data)))
    Story.published.find(story.id)
  end

  test "keeps a verdict with the mark it judged, and holds it while the mark stands" do
    story = placed(logainm(1, "Muckross", lat: 52.01, lng: -9.5))
    Verdicts.record!({ story => [ "right", "", "the friary is in the townland" ] }, judge: "hand", on: Date.new(2026, 12, 20))

    row = Verdicts.rows.fetch(story.id)
    assert_equal [ "right", "-", "hand", "2026-12-20", "1/townland/-", "1000" ], [ row.verdict, row.cause, row.judge, row.judged_on, row.mark, row.radius ]
    assert_equal :fresh, Verdicts.state(story, row)
    assert_equal :unjudged, Verdicts.state(story, nil)
  end

  test "a verdict goes stale when the story moves, and a wrong one when its circle grows; a right one holds in a wider circle" do
    story = placed(logainm(1, "Muckross", lat: 52.01, lng: -9.5))
    Verdicts.record!({ story => [ "right", "-", "-" ] }, judge: "hand")
    right = Verdicts.rows.fetch(story.id)
    assert_equal :fresh, Verdicts.state(story, right.with(radius: "500"))
    assert_equal :stale, Verdicts.state(story, right.with(radius: "500", verdict: "wrong"))
    assert_equal :stale, Verdicts.state(story, right.with(mark: "2/townland/-"))
  end

  test "refuses what is not a verdict" do
    story = placed(logainm(1, "Muckross", lat: 52.01, lng: -9.5))
    assert_raises(ArgumentError) { Verdicts.record!({ story => [ "fine", "-", "-" ] }, judge: "hand") }
  end

  test "shows a judge the place, the mark and the passage" do
    entry = Verdicts.entry(placed(logainm(1, "Muckross", lat: 52.01, lng: -9.5)))
    assert_match "book's name: “Muckross”", entry
    assert_match "a circle of 1000 m (townland)", entry
    assert_match "the friars kept a yew tree", entry
  end
end

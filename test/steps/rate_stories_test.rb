require "test_helper"

class RateStoriesTest < ActiveSupport::TestCase
  setup do
    @book = create_book(title: "The Beauties of the Boyne", author: "W. R. Wilde", published_year: 1849)
  end

  def story(text, quote, title: "A tale", summary: "Something happened.")
    create_story(passage: create_passage(book: @book, text:), title:, quote:, summary:)
  end

  test "rates the stories the phone can say by what the listener would hear, and skips one it cannot say" do
    siege = story("Long ago the castle was besieged for a month. It fell at last.", "the castle was besieged", title: "The siege", summary: "A month's siege.")
    chapel = story("In 1828 a chapel was built at the cross roads.", "a chapel was built", title: "A chapel built")
    misread = story("The bishop confirmed tlie children there.", "the bishop confirmed")
    client = FakeModel.new({ stories: [ { id: siege.id.to_s, band: "set_piece", reason: "A siege with an end." },
                                        { id: "[#{chapel.id}]", band: "dry_record", reason: "Routine building." } ] })

    ratings = RateStories.call([ siege, chapel, misread ], client:).index_by(&:story)

    assert_equal [ 5, "rated", "A siege with an end." ], ratings[siege].values_at(:band, :outcome, :reason)
    assert_equal [ 2, "rated" ], ratings[chapel].values_at(:band, :outcome), "the id is read with or without its brackets"
    assert_equal [ nil, "skipped", "The phone does not say it: a word the dictionary does not know (tlie)." ], ratings[misread].values_at(:band, :outcome, :reason)
    prompt = LlmCall.last.request.dig("messages", 1, "content")
    assert_includes prompt, "[#{siege.id}] The siege\nSummary: A month's siege.\nThe book's words: “Long ago the castle was besieged for a month.”"
    assert_not_includes prompt, "tlie", "a story the phone cannot say is not sent"
  end

  test "keeps a rating made at this version, and asks again for one that failed" do
    siege = story("Long ago the castle was besieged for a month.", "the castle was besieged")
    chapel = story("In 1828 a chapel was built at the cross roads.", "a chapel was built")
    RateStories.call([ siege, chapel ], client: FakeModel.new({ stories: [ { id: siege.id.to_s, band: "good_story", reason: "A siege." } ] }))
    assert_equal [ "failed", "The model gave no band for it." ], chapel.reload.rating.values_at(:outcome, :reason)

    client = FakeModel.new({ stories: [ { id: chapel.id.to_s, band: "dry_record", reason: "A chapel." } ] })
    assert_difference -> { LlmCall.count }, 1 do
      RateStories.call([ siege, chapel ], client:)
    end
    assert_equal [ 4, 2 ], [ siege.reload.rating.band, chapel.reload.rating.band ]
    assert_not_includes LlmCall.last.request.dig("messages", 1, "content"), "besieged", "only the failed one is asked again"
  end

  test "saves a failed call's stories as failed, with why" do
    siege = story("Long ago the castle was besieged for a month.", "the castle was besieged")
    failed = LlmCall.create!(purpose: "rate", model: "fake", request: {}, error: "OpenRouter 400")
    RateStories.call([ siege ], client: FakeModel.new(OpenRouter::Error.new("OpenRouter 400: bad request", failed)))
    assert_equal [ "failed", "The model's rating failed: OpenRouter 400: bad request", failed.id ], siege.rating.values_at(:outcome, :reason, :llm_call_id)
  end
end

require "test_helper"

class RateStoriesTest < ActiveSupport::TestCase
  setup do
    @book = create_book(title: "The Beauties of the Boyne", author: "W. R. Wilde", published_year: 1849)
  end

  def story(text, quote, title: "A tale", summary: "Something happened.")
    create_story(passage: create_passage(book: @book, text:), title:, quote:, summary:)
  end

  def answer(*bands) = { stories: bands.map { |story, band, reason| { id: story.id.to_s, band:, reason: reason || band } } }

  test "asks three times for each story the phone can say and keeps the middle band, and skips one it cannot say" do
    siege = story("Long ago the castle was besieged for a month. It fell at last.", "the castle was besieged", title: "The siege", summary: "A month's siege.")
    chapel = story("In 1828 a chapel was built at the cross roads.", "a chapel was built", title: "A chapel built")
    misread = story("The bishop confirmed tlie children there.", "the bishop confirmed")
    client = FakeModel.new({ stories: [ { id: siege.id.to_s, band: "set_piece", reason: "A siege with an end." }, { id: "[#{chapel.id}]", band: "dry_record", reason: "Routine." } ] },
                           answer([ siege, "good_story" ], [ chapel, "dry_record" ]), answer([ siege, "set_piece", "A siege that fell." ], [ chapel, "worth_a_mention" ]))

    ratings = RateStories.call([ siege, chapel, misread ], client:).index_by(&:story)

    assert_equal [ 5, "rated", "A siege with an end.", [ 5, 4, 5 ] ], [ *ratings[siege].values_at(:band, :outcome, :reason), ratings[siege].given ]
    assert_equal [ 2, [ 2, 2, 3 ] ], [ ratings[chapel].band, ratings[chapel].given ], "the id is read with or without its brackets"
    assert_equal [ nil, "skipped", "The phone does not say it: a word the dictionary does not know (tlie)." ], ratings[misread].values_at(:band, :outcome, :reason)
    prompt = LlmCall.last.request.dig("messages", 1, "content")
    assert_includes prompt, "[#{siege.id}] The siege\nSummary: A month's siege.\nThe book's words: “Long ago the castle was besieged for a month.”"
    assert_not_includes prompt, "tlie", "a story the phone cannot say is not sent"
  end

  test "keeps the lower of two bands until a third comes, and asks again only for what is wanting" do
    siege = story("Long ago the castle was besieged for a month.", "the castle was besieged")
    chapel = story("In 1828 a chapel was built at the cross roads.", "a chapel was built")
    lost = story("The abbey was burned by the Danes.", "The abbey was burned")
    RateStories.call([ siege, chapel, lost ], client: FakeModel.new(answer([ siege, "good_story" ], [ chapel, "dry_record" ]),
                                                                    answer([ siege, "set_piece" ], [ chapel, "worth_a_mention" ]), answer([ siege, "good_story" ])))
    assert_equal [ 2, [ 2, 3 ] ], [ chapel.reload.rating.band, chapel.rating.given ]
    assert_equal [ "failed", "The model gave no band for it." ], lost.reload.rating.values_at(:outcome, :reason)

    client = FakeModel.new(answer([ lost, "good_story" ]), answer([ lost, "good_story" ]), answer([ chapel, "worth_a_mention" ], [ lost, "set_piece" ]))
    assert_difference -> { LlmCall.count }, 3 do
      RateStories.call([ siege, chapel, lost ], client:)
    end
    assert_equal [ 4, 3, 4 ], [ siege.reload.rating.band, chapel.reload.rating.band, lost.reload.rating.band ]
    assert_not_includes LlmCall.order(:id).last(3).map { |call| call.request.dig("messages", 1, "content") }.join, "besieged", "a story with three bands is not asked again"
  end

  test "counts a rate-v2 band given on the words the phone says as the first, and not one given on other words" do
    siege = story("Long ago the castle was besieged for a month.", "the castle was besieged")
    chapel = story("In 1828 a chapel was built at the cross roads.", "a chapel was built")
    request = { messages: [ { role: "system", content: RateStories::SYSTEM }, { role: "user", content: "STORIES:\n\n#{RateStories.entry(Telling.new(siege))}" } ] }
    Rating.create!(story: siege, llm_call: LlmCall.create!(purpose: "rate", model: "fake", request:), band: 4, reason: "Before.", outcome: "rated", rate_version: "rate-v2")
    Rating.create!(story: chapel, band: 3, reason: "Before.", outcome: "rated", rate_version: "rate-v3",
                   bands: [ { "band" => 3, "reason" => "On words since mended.", "llm_call_id" => nil, "words" => "0000000000000000" } ])
    assert_equal 5, RateStories.wanted([ siege, chapel ])

    client = FakeModel.new(answer([ chapel, "dry_record" ]), answer([ siege, "set_piece" ], [ chapel, "dry_record" ]), answer([ siege, "set_piece" ], [ chapel, "dry_record" ]))
    ratings = RateStories.call([ siege, chapel ], client:).index_by(&:story)

    assert_equal [ 5, [ 4, 5, 5 ] ], [ ratings[siege].band, ratings[siege].given ]
    assert_equal [ 2, [ 2, 2, 2 ] ], [ ratings[chapel].band, ratings[chapel].given ]
    assert_equal 0, RateStories.wanted([ siege, chapel ])
  end

  test "asks a call that ran out of tokens again at once, in halves" do
    siege = story("Long ago the castle was besieged for a month.", "the castle was besieged")
    chapel = story("In 1828 a chapel was built at the cross roads.", "a chapel was built")
    ran_out = OpenRouter::Error.new("output reached max_tokens=16000", LlmCall.create!(purpose: "rate", model: "fake", request: {}))
    both = answer([ siege, "good_story" ], [ chapel, "dry_record" ])

    ratings = RateStories.call([ siege, chapel ], client: FakeModel.new(ran_out, both, both, both, both)).index_by(&:story)

    assert_equal [ [ 4, 4, 4 ], [ 2, 2, 2 ] ], [ ratings[siege].given, ratings[chapel].given ]
    asked = LlmCall.where.not(id: ran_out.llm_call).order(:id).map { |call| call.request.dig("messages", 1, "content").scan(/^\[(\d+)\]/).size }
    assert_equal [ 1, 1, 2, 2 ], asked, "the first pass's call ran out, so each story was asked again alone"
  end

  test "saves a failed call's stories as failed, with why" do
    siege = story("Long ago the castle was besieged for a month.", "the castle was besieged")
    failed = LlmCall.create!(purpose: "rate", model: "fake", request: {}, error: "OpenRouter 400")
    error = OpenRouter::Error.new("OpenRouter 400: bad request", failed)
    RateStories.call([ siege ], client: FakeModel.new(error, error, error))
    assert_equal [ "failed", "The model's rating failed: OpenRouter 400: bad request", failed.id ], siege.rating.values_at(:outcome, :reason, :llm_call_id)
  end
end

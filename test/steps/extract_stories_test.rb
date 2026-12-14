require "test_helper"

class ExtractStoriesTest < ActiveSupport::TestCase
  STORY = { "title" => "The yew of Muckross", "summary" => "No one dares cut the yew.", "place_type" => "church or abbey",
            "quote" => "the friars kept a yew tree that no one dared to cut", "place_name" => "Muckross",
            "place_words" => "at Muckross", "within" => nil, "happened" => "the friars kept a yew", "other_names" => [] }.freeze

  test "saves each story with checks against the book" do
    passage = create_passage
    tidied = STORY.merge("title" => "Tidied", "quote" => "the friars kept a yew which no one dared to cut", "place_name" => "Muckross Abbey", "within" => "Kerry")
    extraction = ExtractStories.call(passage, client: FakeModel.new({ "stories" => [ STORY, tidied ] }))

    first, second = extraction.stories
    assert extraction.read?
    assert first.quote_found && first.place_name_found && first.place_words_found
    assert_not second.quote_found, "a tidied quote is not the book's"
    assert_not second.place_name_found, "a name the book does not use is not the book's"
    assert_not second.within_found
    assert_equal passage, extraction.llm_call.subject
  end

  test "keeps only the other names the book has" do
    passage = create_passage(text: "The friars of Muckross, or Irrelagh, kept a yew tree that no one dared to cut.")
    story = STORY.merge("quote" => "kept a yew tree that no one dared to cut", "other_names" => [ "Irrelagh", "Oirbhealach", "Irrelagh" ])
    saved = ExtractStories.call(passage, client: FakeModel.new({ "stories" => [ story ] })).stories.first

    assert_equal [ "Irrelagh" ], saved.other_names, "a name the book does not contain is not kept"
    assert_equal "the friars kept a yew", saved.happened
  end

  test "does not read a passage twice, and retries a failed one" do
    passage = create_passage
    failed = ExtractStories.call(passage, client: FakeModel.new(OpenRouter::Error.new("blank", LlmCall.create!(purpose: "extract", model: "fake", request: {}))))
    assert_equal "failed", failed.status

    ExtractStories.call(passage, client: FakeModel.new({ "stories" => [ STORY ] }))
    assert_equal 1, passage.reload.extraction.stories.count
    assert_equal passage.extraction, ExtractStories.call(passage, client: FakeModel.new)
  end

  test "stops when no call could be made" do
    assert_raises(OpenRouter::Error) { ExtractStories.call(create_passage, client: FakeModel.new(OpenRouter::Error.new("no key"))) }
  end

  test "checks saved stories again without the model, unless the prompt has changed" do
    extraction = ExtractStories.call(create_passage, client: FakeModel.new({ "stories" => [ STORY ] }))
    story = extraction.stories.first
    story.update!(quote_found: false)
    extraction.update!(extract_version: "extract-v1")

    ExtractStories.recheck(extraction.reload)
    assert story.reload.quote_found
    assert_equal [ story.id ], extraction.stories.reload.map(&:id), "the same stories, checked again"
    assert_equal ExtractStories::VERSION, extraction.reload.extract_version

    extraction.llm_call.update!(request: extraction.llm_call.request.merge("messages" => [ { "role" => "system", "content" => "an older prompt" } ]))
    assert_raises(ExtractStories::Error) { ExtractStories.recheck(extraction.reload) }
  end
end

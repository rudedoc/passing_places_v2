require "test_helper"

class MendStoriesTest < ActiveSupport::TestCase
  setup do
    @book = create_book(title: "The Diocese of Meath", author: "A. Cogan", published_year: 1867,
                        text: "Of the townland of Ballyknockane and its chapel.")
  end

  def story(text, quote)
    create_story(passage: create_passage(book: @book, text:), quote:)
  end

  test "makes the corrections it can check and refuses the rest, with why" do
    bishop = story("The bishop confirmed tlie children of the parish at Ballyknoekane. He rode home after.", "The bishop confirmed")
    fixes = [ { misread: "tlie", correction: "the" }, { misread: "Ballyknoekane", correction: "Ballyknockane" },
              { misread: "bishop", correction: "archdeacon" }, { misread: "parishes", correction: "parish" },
              { misread: "children", correction: "childern" } ]

    mending = MendStories.call([ bishop ], client: FakeModel.new({ passages: [ { id: "[#{bishop.id}]", fixes:, kept: [] } ] })).sole

    assert_equal "The bishop confirmed the children of the parish at Ballyknockane.", mending.text
    assert_equal "The bishop confirmed tlie children of the parish at Ballyknoekane.", mending.original
    assert_equal [ "mended", [], "2 corrections made, 3 refused." ], [ mending.outcome, mending.unknown, mending.reason ]
    reasons = mending.fixes.to_h { |fix| [ fix["misread"], fix["reason"] ] }
    assert_equal({ "tlie" => nil, "Ballyknoekane" => nil, "bishop" => "changes too many letters (8)", "parishes" => "not in the book's sentences",
                   "children" => "childern is neither in the dictionary nor in the book" }, reasons, "a name is found in the book")
    assert mending.sayable?
    assert_includes LlmCall.last.request.dig("messages", 1, "content"),
                    "[#{bishop.id}]\nThe book's words: “The bishop confirmed tlie children of the parish at Ballyknoekane.”\nNot in the dictionary: tlie"
  end

  test "refuses a name the book does not hold, though the dictionary knows it" do
    bridget = story("The well of St. Bridget is near the chapel.", "The well of St. Bridget")
    fixes = [ { misread: "Bridget", correction: "Brigid" } ]

    mending = MendStories.call([ bridget ], client: FakeModel.new({ passages: [ { id: bridget.id.to_s, fixes:, kept: [] } ] })).sole

    assert_equal [ "unchanged", [ "Brigid, a name, is not in the book" ] ], [ mending.outcome, mending.refused.map { |fix| fix["reason"] } ]
  end

  test "corrects a one-off garble to a name another book holds, but the author's spelling only to the book's" do
    create_book(text: "Lord Halifax and the Earl of Clanricarde.")
    @book.update!(text: "#{@book.text} Clanrickarde, Clanrickarde and Clanrickarde.")
    lord = story("Lord Llalifax met the Earl of Clanrickarde at the ford.", "Lord Llalifax met the Earl")
    fixes = [ { misread: "Llalifax", correction: "Halifax" }, { misread: "Clanrickarde", correction: "Clanricarde" } ]

    mending = MendStories.call([ lord ], client: FakeModel.new({ passages: [ { id: lord.id.to_s, fixes:, kept: [] } ] })).sole

    assert_equal "Lord Halifax met the Earl of Clanrickarde at the ford.", mending.text
    assert_equal [ "Clanricarde, a name, is not in the book" ], mending.refused.map { |fix| fix["reason"] }, "the book spells it so three times"
  end

  test "checks the model's answers again without asking it" do
    lord = story("Lord Llalifax met the Earl at the ford.", "Lord Llalifax met the Earl")
    create_book(text: "Lord Halifax.")
    MendStories.call([ lord ], client: FakeModel.new({ passages: [ { id: lord.id.to_s, fixes: [ { misread: "Llalifax", correction: "Halifax" } ], kept: [] } ] }))
    lord.mending.update!(mend_version: "mend-v0", outcome: "unchanged", text: lord.mending.original,
                         fixes: [ { "misread" => "Llalifax", "correction" => "Halifax", "outcome" => "refused", "reason" => "an older rule" } ])

    assert_no_difference -> { LlmCall.count } do
      MendStories.recheck(Mending.all)
    end
    assert_equal [ "mended", "Lord Halifax met the Earl at the ford.", MendStories::VERSION ], lord.reload.mending.values_at(:outcome, :text, :mend_version)
  end

  test "lets a misreading that is no word change half its letters, and a correction's own words need no vouching" do
    @book.update!(text: "#{@book.text} Without the knowinge of the bishop.")
    cross = story("The Iliyh cross stood without the knowingo of the parish.", "The Iliyh cross stood")
    fixes = [ { misread: "Iliyh", correction: "High" }, { misread: "knowingo", correction: "knowinge" }, { misread: "stood", correction: "was" } ]

    mending = MendStories.call([ cross ], client: FakeModel.new({ passages: [ { id: cross.id.to_s, fixes:, kept: [] } ] })).sole

    assert_equal "The High cross stood without the knowinge of the parish.", mending.text
    assert_equal [ "changes too many letters (5)" ], mending.refused.map { |fix| fix["reason"] }, "a word keeps the third"
    assert mending.sayable?, "knowinge, an old spelling found in the book, came from a correction"
  end

  test "keeps a word the model vouches for, holds back one nobody vouched for, and does not read one too long to say" do
    daimhliag = story("The friars raised a daimhliag of stone there.", "The friars raised")
    enemie = story("The monks fled from the enemie at night.", "The monks fled")
    yth = story("The bishop came on May yth to the chapel.", "The bishop came")
    long = story("The road ran past #{Array.new(154, 'field').join(' ')}.", "The road ran past")
    client = FakeModel.new({ passages: [ { id: daimhliag.id.to_s, fixes: [], kept: [ "Daimhliag" ] }, { id: enemie.id.to_s, fixes: [], kept: [] },
                                         { id: yth.id.to_s, fixes: [], kept: [ "yth" ] } ] })

    mendings = MendStories.call([ daimhliag, enemie, yth, long ], client:).index_by(&:story)

    assert_equal [ [], [ "yth" ] ], mendings[yth].values_at(:kept, :unknown), "a fragment of three letters is not kept as the author's"

    assert_equal [ "unchanged", [ "daimhliag" ], [], "No correction made. Kept as the author's: daimhliag." ],
                 mendings[daimhliag].values_at(:outcome, :kept, :unknown, :reason)
    assert mendings[daimhliag].sayable?
    assert_equal [ "unchanged", [ "enemie" ], "No correction made. Still unknown: enemie." ], mendings[enemie].values_at(:outcome, :unknown, :reason)
    assert_not mendings[enemie].sayable?
    assert_equal [ enemie, yth ], Mending.unsure.order(:story_id).map(&:story), "the ones still holding a word nobody vouched for"
    assert_equal [ "skipped", "Not read: too long to say (158 words of the book's)." ], mendings[long].values_at(:outcome, :reason)
    assert_not_includes LlmCall.last.request.dig("messages", 1, "content"), "field", "a story too long to say is not sent"
  end

  test "reads a passage listing many unknown words alone, and asks again at once in halves when a call runs out" do
    latin = story("The charter says #{Array.new(MendStories::HEAVY) { |i| "zq#{(97 + i).chr}rn" }.join(' ')}.", "The charter says")
    bishop, abbot = story("The bishop rode home.", "The bishop rode home"), story("The abbot rode home.", "The abbot rode home")
    ran_out = OpenRouter::Error.new("output reached max_tokens=16000", LlmCall.create!(purpose: "mend", model: "fake", request: {}))
    answer = ->(story) { { passages: [ { id: story.id.to_s, fixes: [], kept: [] } ] } }

    mendings = MendStories.call([ latin, bishop, abbot ], client: FakeModel.new(ran_out, answer.(bishop), answer.(abbot), ran_out)).index_by(&:story)

    asked = LlmCall.where.not(id: ran_out.llm_call).order(:id).map { |call| call.request.dig("messages", 1, "content").scan(/^\[(\d+)\]$/).flatten.map(&:to_i) }
    assert_equal [ [ bishop.id ], [ abbot.id ] ], asked, "the two read together ran out, so each was asked again alone; the charter was read alone"
    assert_equal %w[unchanged unchanged], [ mendings[bishop].outcome, mendings[abbot].outcome ]
    assert_equal [ "failed", "The model's reading failed: output reached max_tokens=16000" ], mendings[latin].values_at(:outcome, :reason), "one alone is not split"
  end

  test "keeps a mending made at this version, asks again for one that failed, and saves a failed call as failed" do
    daimhliag = story("The friars raised a daimhliag of stone there.", "The friars raised")
    enemie = story("The monks fled from the enemie at night.", "The monks fled")
    MendStories.call([ daimhliag, enemie ], client: FakeModel.new({ passages: [ { id: daimhliag.id.to_s, fixes: [], kept: [ "daimhliag" ] } ] }))
    assert_equal [ "failed", "The model gave no answer for it." ], enemie.reload.mending.values_at(:outcome, :reason)

    failed = LlmCall.create!(purpose: "mend", model: "fake", request: {}, error: "OpenRouter 400")
    assert_no_difference -> { Mending.where(outcome: "unchanged").count } do
      MendStories.call([ daimhliag, enemie ], client: FakeModel.new(OpenRouter::Error.new("OpenRouter 400: bad request", failed)))
    end
    assert_equal [ "failed", "The model's reading failed: OpenRouter 400: bad request", failed.id ], enemie.reload.mending.values_at(:outcome, :reason, :llm_call_id)
    assert_equal "unchanged", daimhliag.reload.mending.outcome, "the current mending is kept, not asked again"
  end
end

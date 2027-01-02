require "test_helper"

# Which of a passage's sentences tell a story whole: chosen by number, checked, asked again once.
class ChooseStretchTest < ActiveSupport::TestCase
  TEXT = "Kilbride is gone; a cemetery remains. Mageoghegan was full of family pride. He had two fine horses. " \
         "A man offered him ten pounds for them, as the law let him. Mageoghegan shot his two horses in the street. " \
         "Nobody there but laughed. After this he came to town behind a pair of oxen.\n\n" \
         "THE PENAL TIMES 61\n\nThe ruins are thus described by Archdall:".freeze

  setup do
    @book = create_book(title: "The Diocese of Meath", author: "A. Cogan", published_year: 1867, counties: [ "Kerry" ])
    @story = told("Mageoghegan shot his two horses in the street", title: "Mageoghegan's horses", summary: "John Mageoghegan shot his horses sooner than sell them.")
  end

  def told(quote, passage: create_passage(book: @book, text: TEXT), **attributes)
    story = create_story(passage:, quote:, place_name: "Muckross", place_name_found: true, **attributes)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(7, "Muckross"))))
    story.reload
  end

  def choice(first, last, story: 1, named: true) = { story:, first:, last:, named:, why: "all of it" }
  def choose(*answers, stories: [ @story ]) = ChooseStretch.call(stories, client: FakeModel.new(*answers.map { |choices| { stories: Array.wrap(choices) } }))

  test "has the whole story read aloud, without the summary that gives its end away" do
    before = Telling.new(@story)
    assert_equal "Mageoghegan shot his two horses in the street.", before.words

    stretch = choose(choice(2, 7)).sole
    assert_equal [ "chosen", 2, 7, [], "all of it" ], stretch.values_at(:outcome, :first_sentence, :last_sentence, :faults, :reason)
    telling = Telling.new(@story.reload)
    assert telling.whole?
    assert_equal "Mageoghegan was full of family pride. He had two fine horses. A man offered him ten pounds for them, as the law let him. " \
                 "Mageoghegan shot his two horses in the street. Nobody there but laughed. After this he came to town behind a pair of oxen.", telling.words
    assert_equal "#{telling.opening} From The Diocese of Meath, by A. Cogan, published in 1867: “#{telling.words}”", telling.text
    assert_equal telling.words, TEXT[telling.shown_range]
    prompt = LlmCall.last.request.dig("messages", 1, "content")
    assert_includes prompt, "[2] (6) Mageoghegan was full of family pride."
    assert_includes prompt, "1. Mageoghegan's horses. John Mageoghegan shot his horses sooner than sell them. First is said: “#{telling.opening}” Its heart: sentences 5."
  end

  test "asks again, saying what is wrong, and says the summary first of one that still does not name whom it is of" do
    stretch = choose(choice(3, 9), choice(3, 7)).sole
    assert_equal [ "chosen", 3, 7, false ], stretch.values_at(:outcome, :first_sentence, :last_sentence, :named)
    assert_equal [ "it opens with “He had two fine”: start at the sentence that says who or what is meant, if the passage has it",
                   "it ends on a sentence that leads on to something else (“…he ruins are thus described by Archdall:”)",
                   "it runs through a heading or a note, sentence 8 (“THE PENAL TIMES 61”)" ], stretch.faults
    assert_includes LlmCall.last.request.dig("messages", 1, "content"), "1. You chose 3 to 9: it opens with “He had two fine”"
    assert_includes Telling.new(@story.reload).text, "#{@story.summary} From"
  end

  test "drops a heading left at its end, and does without a choice that still breaks a rule" do
    assert_equal [ "chosen", 7 ], choose(choice(2, 9), choice(2, 9)).sole.values_at(:outcome, :last_sentence)
    Stretch.delete_all
    failed = choose(choice(2, 4), choice(2, 40)).sole
    assert_equal [ "failed", "Not used: there are no such sentences.", [ "it leaves out the story's own sentences (5)" ] ], failed.values_at(:outcome, :reason, :faults)
    assert_equal "Mageoghegan shot his two horses in the street.", Telling.new(@story.reload).words
    assert_equal [ @story ], ChooseStretch.wanted([ @story ]), "a failure is asked about again"
  end

  test "keeps an ending the scanner left a comma after" do
    passage = create_passage(book: @book, text: "Sir Charles charged the enemy at the gates. He received a mortal shot, and expired May 7th, 1642. — Lodge,")
    story = told("Sir Charles charged the enemy at the gates", passage:)
    assert_equal [ 2, [] ], choose(choice(1, 2), stories: [ story ]).sole.values_at(:last_sentence, :faults)
  end

  test "goes on into the next story where that is what came of it, not where it is another event" do
    passage = create_passage(book: @book, text: "The troops met the rebels at Clonard. Their leader was taken, and executed at Edenderry. In 1830 a chapel was built at Clonard.")
    rebels = told("The troops met the rebels at Clonard", passage:)
    leader = told("Their leader was taken, and executed at Edenderry", passage:, extraction: rebels.extraction)
    chapel = told("In 1830 a chapel was built at Clonard", passage:, extraction: rebels.extraction)
    rows = choose([ choice(1, 1, story: 1), choice(1, 2, story: 2), choice(3, 3, story: 3) ], stories: [ rebels, leader, chapel ]).index_by(&:story_id)
    assert_equal [ 2, 2, 3 ], [ rebels, leader, chapel ].map { |story| rows[story.id].last_sentence }
  end

  test "says which of the passage's other stories are of the same place, as only one of them is ever heard" do
    passage = create_passage(book: @book, text: "A maiden built the tower at Muckross. A recluse lived on top of it. A chapel was built at Torc.")
    maiden = told("A maiden built the tower at Muckross", passage:, title: "The maiden")
    told("A recluse lived on top of it", passage:, extraction: maiden.extraction, title: "The recluse")
    create_story(passage:, extraction: maiden.extraction, quote: "A chapel was built at Torc", title: "The chapel")
    assert_equal 2, choose(choice(1, 2), stories: [ maiden.reload ]).sole.last_sentence
    line = LlmCall.last.request.dig("messages", 1, "content").lines.grep(/\A1\. The maiden/).sole
    assert_includes line, "Of the same place: “The recluse”."
    assert_not_includes line, "The chapel"
  end

  test "asks again of a run through a sentence a footnote broke" do
    passage = create_passage(book: @book, text: "Dunmoe Castle stands high above the ford. It was f Transactions of the Academy, by a Mr. Wakeman, and it is an oblong pile of stone with towers. Captain Power held Dunmoe with a few men.")
    story = told("Captain Power held Dunmoe with a few men", passage:)
    stretch = choose(choice(1, 3), choice(3, 3), stories: [ story ]).sole
    assert_equal [ 3, [ "it runs through a sentence broken by a footnote, sentence 2: start after it or stop before it" ] ], stretch.values_at(:first_sentence, :faults)
  end

  test "reads a passage once for all its stories, and not again" do
    oxen = told("After this he came to town behind a pair of oxen", passage: @story.passage, title: "The oxen")
    assert_equal [ [ 2, 7 ], [ 7, 7 ] ], choose([ choice(2, 7), choice(7, 7, story: 2, named: false) ], stories: [ @story, oxen ]).order(:story_id).pluck(:first_sentence, :last_sentence)
    assert_equal 1, LlmCall.count
    assert_empty ChooseStretch.wanted([ @story, oxen ])
    assert_not Telling.new(oxen.reload).whole?, "it says no more than the sentence its quote is in"
  end

  test "stops short of a sentence that holds a word nobody vouched for, until MendStories has read it" do
    passage = create_passage(book: @book, text: TEXT.sub("two fine horses", "two fiiie horses"))
    story = told("Mageoghegan shot his two horses in the street", passage:, summary: "John Mageoghegan shot his horses sooner than sell them.")
    choose(choice(2, 7), stories: [ story ])
    telling = Telling.new(story.reload)
    assert_equal [ "A man offered him ten pounds", nil ], [ telling.words[0, 28], telling.why_not ]
    assert_includes telling.text, story.summary, "its first sentence, which named him, is not said"

    fix = { misread: "fiiie", correction: "fine" }
    mending = MendStories.call([ story ], client: FakeModel.new({ passages: [ { id: story.id.to_s, fixes: [ fix ], kept: [] } ] })).sole
    assert_includes mending.original, "two fiiie horses"
    assert_includes Telling.new(story.reload).text, "“Mageoghegan was full of family pride. He had two fine horses."
    assert_empty MendStories.unread([ story ])
    story.stretch.destroy!
    assert_equal [ story ], MendStories.unread([ story.reload ]).map(&:story), "its sentences are others now"
  end
end

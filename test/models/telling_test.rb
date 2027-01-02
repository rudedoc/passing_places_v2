require "test_helper"

# What the phone says of a story: where, the summary unless the book says it, and the
# book's whole sentences around the quote, mended of the scan's marks but not reworded.
class TellingTest < ActiveSupport::TestCase
  DICTIONARY = Dictionary.new(%w[the abbey stood river prelate founded here burned later nothing remains his body was carried
                                 buried field from long ago and canons regular went away people dared cut kept yew])

  setup do
    @book = create_book(title: "The Beauties of the Boyne", author: "W. R. Wilde", published_year: 1849, counties: [ "Meath" ])
  end

  def told(text, quote, summary: "An abbey was founded.", author: @book.author)
    @book.update!(author:)
    story = create_story(passage: create_passage(book: @book, text:), quote:, summary:, place_name: "Newtown", place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(1, "Newtown", county: "Meath"))))
    Telling.new(story, dictionary: DICTIONARY)
  end

  test "says the whole sentences the quote sits in, not stopping at a saint's title or an initial, mended of the scan's marks" do
    telling = told("The abbey stood by the river. In 1206 the prelate , St. Simon of W. R. Rochfort, founded here an abbey ; " \
                   "it was ^burned later.* Nothing remains.", "Simon of W. R. Rochfort, founded here an abbey")
    assert_equal "In 1206 the prelate, St. Simon of W. R. Rochfort, founded here an abbey; it was burned later.", telling.sentences
    assert_nil telling.why_not
  end

  test "says the sentences as MendStories corrected them, and the book's own when they have changed since" do
    telling = told("Long ago the canons regular founded here an abbey. They went away.", "the canons regular founded here")
    Mending.create!(story: telling.story, outcome: "mended", original: "Long ago tlie canons regular founded here an abbey and a mill.",
                    text: "Long ago the canons regular founded here an abbey and a mill.", reason: "x", mend_version: "test")
    assert_equal "Long ago the canons regular founded here an abbey.", Telling.new(telling.story.reload, dictionary: DICTIONARY).sentences,
                 "a reading of other sentences is not used"

    scanned = told("Long ago tlie canons regular founded here an abbey. They went away.", "canons regular founded here")
    assert_equal "a word the dictionary does not know (tlie)", scanned.why_not
    Mending.create!(story: scanned.story, outcome: "mended", original: scanned.book_sentences, reason: "x", mend_version: "test",
                    text: "Long ago the canons regular founded here an abbey.")
    mended = Telling.new(scanned.story.reload, dictionary: DICTIONARY)
    assert_equal [ "Long ago the canons regular founded here an abbey.", nil ], [ mended.sentences, mended.why_not ]
    assert_equal "Long ago tlie canons regular founded here an abbey.", Telling.new(scanned.story, dictionary: DICTIONARY, mended: false).sentences

    scanned.story.mending.update!(unknown: [ "tlie" ], outcome: "unchanged", text: scanned.book_sentences)
    assert_equal "a word the dictionary does not know (tlie)", Telling.new(scanned.story.reload, dictionary: DICTIONARY).why_not
  end

  test "drops the summary when the book's words say most of it, and keeps it when they do not" do
    text = "Long ago the canons regular founded here an abbey. They went away."
    repeated = told(text, "the canons regular founded here", summary: "The canons regular founded an abbey here.")
    assert repeated.repeats?
    assert_equal "Somewhere in the townland of Newtown. From The Beauties of the Boyne, by W. R. Wilde, published in 1849: “Long ago the canons regular founded here an abbey.”",
                 repeated.text
    kept = told(text, "the canons regular founded here", summary: "Augustinians settled by the Boyne.")
    assert_not kept.repeats?
    assert_includes kept.text, "Newtown. Augustinians settled by the Boyne. From The Beauties of the Boyne, by W. R. Wilde,"
  end

  test "says a summary the book's words repeat when they open with a he they do not name, and it does" do
    text = "Long ago he founded here an abbey. They went away."
    unnamed = told(text, "he founded here an abbey", summary: "Long ago Simon Rochfort founded an abbey here.")
    assert unnamed.repeats? && unnamed.unnamed?
    assert_includes unnamed.text, "Newtown. Long ago Simon Rochfort founded an abbey here. From The Beauties"
    [ "Long ago the Prelate founded an abbey here.", "Long ago an abbey was founded here at Newtown.", "Founded here in February, an abbey." ].each do |summary|
      assert_not told(text, "he founded here an abbey", summary:).summary_said?, summary
    end
    assert_not told("Long ago Rochfort said he founded here an abbey.", "he founded here an abbey", summary: "Simon Rochfort founded an abbey here.").summary_said?
  end

  test "leaves out the marks of footnotes, and nothing else, in what is said and shown, not in what is read and rated" do
    { "He founded here an abbey.t" => "He founded here an abbey.", "The abbey stood here.1 Nothing remains" => "The abbey stood here. Nothing remains",
      "The river, § and the abbey,f burned." => "The river, and the abbey, burned.", "It burned.”2" => "It burned.”",
      "It burned in 1206. 40 people went, J. Field and p.5 too" => "It burned in 1206. 40 people went, J. Field and p.5 too" }.each do |scanned, said|
      assert_equal said, scanned.gsub(Telling::NOTE, "")
    end
    telling = told("In 1206 the prelate founded here an abbey.t\n\nNothing remains.", "the prelate founded here")
    assert_equal [ "In 1206 the prelate founded here an abbey.t", "In 1206 the prelate founded here an abbey." ], [ telling.sentences, telling.words ]
    assert_includes telling.text, "“In 1206 the prelate founded here an abbey.”"
  end

  test "leaves out a footnote's number or letter in brackets, and keeps a list's" do
    { "It dates from 1806 (1)." => "It dates from 1806.", "He took the town(a); and left" => "He took the town; and left", "It was burned\" (i)" => "It was burned\"",
      "(2) A headstone stood here." => "A headstone stood here.", "either (a) as a tale or (b) as a joke" => "either (a) as a tale or (b) as a joke",
      "He died (in 1806)." => "He died (in 1806)." }.each { |scanned, said| assert_equal said, scanned.gsub(Telling::NOTE, "") }
  end

  test "puts its quotation marks right, and makes them single inside its own" do
    telling = told('Long ago the prelate founded here " the abbey ", and " people dared cut the yew.', "the prelate founded here")
    assert_equal "Long ago the prelate founded here “the abbey”, and “people dared cut the yew.”", telling.words
    assert telling.text.end_with?(": “Long ago the prelate founded here ‘the abbey’, and ‘people dared cut the yew.’”")
  end

  test "is not said when it holds letters or signs no voice can say, but is fit to be rated" do
    telling = told("Long ago the prelate founded here an abbey <«f.", "the prelate founded here an abbey")
    assert_equal [ "letters or signs no voice can say (<«f.)", nil ], [ telling.why_not, telling.why_unfit ]
  end

  test "names the book when its author is unknown" do
    telling = told("Long ago the canons regular founded here an abbey.", "the canons regular founded here", author: "Anonymous")
    assert_includes telling.text, "Newtown. From The Beauties of the Boyne, published in 1849: “Long ago"
  end

  test "is not said when its sentences are too long, or hold a word the dictionary does not know" do
    long = told("Long ago #{'the canons regular went away and ' * 25}nothing remains.", "the canons regular went away")
    assert_equal "too long to say (154 words of the book's)", long.why_not
    assert_equal "the canons regular went away", long.shown, "a page keeps to the quote"
    misread = told("His body was carried from the field and buried by tlie river.", "his body was carried from the field")
    assert_equal "a word the dictionary does not know (tlie)", misread.why_not
    lost = told("Long ago the canons regular founded here an abbey.", "words the book does not have")
    assert_equal "the book's words not found in its passage", lost.why_not
  end
end

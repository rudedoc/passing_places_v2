require "test_helper"

class MeasureBookTest < ActiveSupport::TestCase
  DICTIONARY = Dictionary.new(%w[the castle stood above river where king held court that which was fair town trim grange came from])
  PLACES = PlaceNames.new({ "Trim" => [ "Meath" ], "Kells" => [ "Meath", "Kilkenny" ], "Grange" => [ "Cork" ], "Dublin" => [ "Dublin" ] },
                          Set["Trim", "Kells", "Dublin"])

  def measure(text) = MeasureBook.call(create_book(text:), dictionary: DICTIONARY, place_names: PLACES)

  test "a clean text passes, and its place names are counted" do
    measurement = measure("The castle stood above the river at Trim. The king held court at Kells, which was fair.")

    assert measurement.passed?
    assert_equal 0.0, measurement.metrics["unknown_words"]
    assert_equal [ [ "Kells", 1 ], [ "Trim", 1 ] ], measurement.evidence["place_names"]
    assert_equal 50.0, measurement.metrics["namesakes"], "Kells is in two counties"
    assert_equal 100.0, measurement.metrics["focus"], "both are in Meath"
  end

  test "an English word counts as a place only mid-sentence, and only when a town has the name" do
    measurement = measure("Trim was fair. The king came from Trim. The castle stood above the Grange.")

    assert_equal [ [ "Trim", 1 ] ], measurement.evidence["place_names"]
  end

  test "OCR damage fails the gates, and says which" do
    text = "Tlie castle stood ^ above tlie river ■ wliich was fair. The an- cient king held court.\n\nTRIM CASTLE.\n\n" * 5
    measurement = measure(text)

    assert_not measurement.passed?
    assert_match(/garbled/, measurement.failures.join)
    assert_match(/split_words/, measurement.failures.join)
    assert_match(/page_furniture/, measurement.failures.join)
    assert_includes measurement.evidence["page_furniture"], [ "TRIM CASTLE.", 5 ]
  end

  test "paragraphs starting in lowercase are broken" do
    measurement = measure("The castle stood above the river\n\nwhere the king held court.\n\nThe town was fair.")

    assert_in_delta 33.33, measurement.metrics["broken_paragraphs"]
    assert_includes measurement.failures.join, "broken_paragraphs"
  end

  test "transcribers' marks are not garbling" do
    assert_equal 0.0, measure("=The castle= stood | above + the river.").metrics["garbled"]
  end

  test "the gate passes, fails, and lapses when the text changes" do
    book = create_book(text: "The castle stood above the river.")
    assert_equal "not measured", book.gate

    MeasureBook.call(book, dictionary: DICTIONARY, place_names: PLACES)
    assert book.reload.cleared?

    book.update!(text: "The castle fell.")
    assert_match(/measure again/, book.gate)
    assert_not book.cleared?
  end

  test "a book that failed is read only when config/books.yml records why, and only on the measured text" do
    book = create_book(text: "Tlie castle ^ stood above tlie river ■ wliich was fair.")
    MeasureBook.call(book, dictionary: DICTIONARY, place_names: PLACES)
    assert_not book.reload.cleared?

    book.update!(read_despite_gate: "a 20-passage sample read as well as a proofread book")
    assert book.cleared?
    assert book.read_by_decision?

    book.update!(text: "The castle fell.")
    assert_not book.cleared?, "the reason was given for the text that was measured"
  end
end

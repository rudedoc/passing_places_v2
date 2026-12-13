require "test_helper"

class LoadBookTest < ActiveSupport::TestCase
  ORIGINAL = <<~TEXT.gsub("\n", "\r\n")
    The Project Gutenberg eBook of Killarney
    *** START OF THE PROJECT GUTENBERG EBOOK 45144 ***
    CHAPTER I

    Killarney--in Irish "the Church of the Sloes"--though but a small
    town, is the centre of the district.

    Aghadoe, 12
    Arbutus, The, 26
    Black Valley, 20

    *** END OF THE PROJECT GUTENBERG EBOOK 45144 ***
    Licence text.
  TEXT

  test "cuts the header and licence, joins wrapped lines and keeps a list's lines" do
    book = create_book(text: nil, original_text: ORIGINAL)
    LoadBook.call(book)

    assert_equal [ "CHAPTER I", "Killarney--in Irish \"the Church of the Sloes\"--though but a small town, is the centre of the district.",
                   "Aghadoe, 12\nArbutus, The, 26\nBlack Valley, 20" ], book.text.split("\n\n")
    assert_equal "load-v1", book.load_version
  end

  test "refuses to delete passages unless forced" do
    book = create_book(text: "old text", original_text: ORIGINAL)
    create_passage(book:)

    assert_raises(LoadBook::Error) { LoadBook.call(book) }
    LoadBook.call(book, force: true)
    assert_empty book.passages.reload
  end
end

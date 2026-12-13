require "test_helper"

class SplitBookTest < ActiveSupport::TestCase
  test "keeps headings as chapters, never crosses one, and sets lists apart" do
    long = "The friars of Muckross kept the yew. " * 120 # about 4,400 characters
    text = [ "CONTENTS", "I. MUCKROSS 5", "CHAPTER I", "MUCKROSS", long, "A second paragraph.", "_ROSS CASTLE_", "Ross stood on the lake.", "GERALD GRIFFIN.", "More of Ross." ].join("\n\n")
    book = create_book(text:)

    passages = SplitBook.call(book)

    assert_equal [ [ "CONTENTS", "list" ], [ "CHAPTER I — MUCKROSS", "prose" ], [ "CHAPTER I — MUCKROSS", "prose" ], [ "_ROSS CASTLE_", "prose" ] ],
                 passages.map { |passage| [ passage.chapter, passage.kind ] }
    assert_equal "Ross stood on the lake.\n\nGERALD GRIFFIN.\n\nMore of Ross.", passages.last.text
    passages.each { |passage| assert_equal passage.text, book.text[passage.start_offset...passage.end_offset] }
  end

  test "refuses to delete stories unless forced" do
    book = create_book(text: "One paragraph about Ross.")
    create_story(passage: create_passage(book:))

    assert_raises(SplitBook::Error) { SplitBook.call(book) }
    assert_equal 1, SplitBook.call(book, force: true).size
    assert_equal 0, Story.count
  end
end

require "test_helper"

class LoadScanTest < ActiveSupport::TestCase
  DICTIONARY = Dictionary.new(%w[communicate twenty four castle stood above the river])

  # Three pages of OCR text, as the Internet Archive serves it: double spaces,
  # page numbers, a running head, a footnote, and words broken at line ends.
  ORIGINAL = <<~TEXT
    Digitized  by  the  Internet  Archive


    CHAPTER  I.

    The  castle  stood  above  the  river  for  twenty-
    four  years,  until  the  Earl  sought  to  commu-
    nicate  with  the  Prior  of  Kilmain-
    ham,  and  was  taken  in  the  town  of

    *  In  1425  the  lordship  belonged  to  Talbot.


    62


    TRIM  CASTLE.


    Trim,  where  he  died ^ that  year.

    The  next  year  the  parliament  met.


    TRIM  CASTLE.  63


    TRIM  CASTLE.

    A  new  paragraph  begins  here.


    64


    TRIM  CASTLE.

    Another  begins  with  a  do^ren  marks.
  TEXT

  def scan(original = ORIGINAL) = create_book(provider: "internet_archive", text: nil, original_text: original)

  test "drops page furniture, joins a paragraph across a page, and moves its footnote after it" do
    book = LoadScan.call(scan, dictionary: DICTIONARY)

    assert_equal [ "CHAPTER I.",
                   "The castle stood above the river for twenty-four years, until the Earl sought to communicate with the Prior of " \
                   "Kilmainham, and was taken in the town of Trim, where he died that year.",
                   "* In 1425 the lordship belonged to Talbot.",
                   "The next year the parliament met.",
                   "A new paragraph begins here.",
                   "Another begins with a do^ren marks." ], book.text.split("\n\n")
    assert_equal LoadScan::VERSION, book.load_version
  end

  test "mends a word broken at a line end with ¬, as with a hyphen" do
    book = LoadScan.call(scan("The  castle  stood  above  the  river,  until  the  Earl  sought  to  com¬ \nmunicate  with  the  Prior.\n"), dictionary: DICTIONARY)

    assert_equal "The castle stood above the river, until the Earl sought to communicate with the Prior.", book.text
  end

  test "reports each change with examples" do
    report = LoadScan.call(scan, dictionary: DICTIONARY).load_report

    assert_equal 2, report["page_numbers"]["count"]
    assert_equal [ [ "TRIM CASTLE.", 3 ], [ "TRIM CASTLE. 63", 1 ] ], report["running_heads"]["examples"]
    assert_equal [ "Kilmain-ham", "commu-nicate" ], report["words_joined"]["examples"].map(&:first)
    assert_equal [ [ "twenty-four", 1 ] ], report["hyphens_kept"]["examples"]
    assert_equal 1, report["marks_removed"]["count"], "the ^ inside do^ren marks a misread word, and stays"
    assert_equal 1, report["digitized"]["count"]
  end

  test "a paragraph starting in lowercase continues the one before a caption" do
    book = LoadScan.call(scan("He built a house with a stone\n\nThe Church of Finglas.\n\nchimney and two rooms.\n"), dictionary: DICTIONARY)

    assert_equal [ "He built a house with a stone chimney and two rooms.", "The Church of Finglas." ], book.text.split("\n\n")
  end

  test "loads only scans, and loaders refuse each other's books" do
    assert_raises(LoadBook::Error) { LoadScan.call(create_book(original_text: "x"), dictionary: DICTIONARY) }
    assert_raises(LoadBook::Error) { LoadBook.call(scan) }
  end
end

require "test_helper"

class FindBooksTest < ActiveSupport::TestCase
  MEATH = Target.new(key: "meath", name: "Meath", county: nil, towns: %w[Trim Kells], terms: %w[Boyne])
  TEXT = { restricted: false, text_url: "https://archive.org/download/x/x_djvu.txt", text_bytes: 400_000 }.freeze

  test "ranks every hit by its record, and shortlists the best whose text can be downloaded" do
    archive = FakeArchive.new(
      { '"Meath"' => [ archive_hit("history-meath", "History of the County of Meath", subjects: [ "Meath (Ireland) -- History" ]),
                       archive_hit("meath-returns", "Returns of the County of Meath") ],
        '"Trim"' => [ archive_hit("trim-lending", "Trim and its Castle"), archive_hit("history-meath-3", "History of the County of Meath [microform]: an historical account"), archive_hit("trim-none", "Trim Tales"),
                      archive_hit("trim-short", "Trim: its Antiquities"), archive_hit("history-meath-2", "History of the County of Meath") ],
        '"Boyne"' => [ archive_hit("boyne", "Legends of the Boyne") ] },
      { "history-meath" => TEXT, "trim-lending" => TEXT.merge(restricted: true), "trim-none" => TEXT.merge(text_url: nil),
        "trim-short" => TEXT.merge(text_bytes: 9_000), "boyne" => InternetArchive::Error.new("archive.org /metadata/boyne → 503") }
    )

    found = FindBooks.call(MEATH, archive:, gutenberg: FakeGutenberg.new).index_by(&:identifier)

    assert_equal 1, found["history-meath"].rank
    assert_equal "shortlisted", found["history-meath"].outcome
    assert_equal [ "title names Meath +3", "subjects name it +1", "“history” in the title +1" ], found["history-meath"].score_reasons
    assert_equal TEXT[:text_url], found["history-meath"].text_url
    assert_equal "Another copy of the same volume ranks higher: history-meath.", found["history-meath-2"].reason.split(". ", 2).last
    assert_match "A lending copy", found["trim-lending"].reason
    assert_match "No text file", found["trim-none"].reason
    assert_match "9 KB of text", found["trim-short"].reason
    assert_equal "failed", found["boyne"].outcome
    assert_equal(-2, found["meath-returns"].score, "Meath +3, returns −5")
    assert_match "needs 3", found["meath-returns"].reason
    assert_match "ranks higher: history-meath", found["history-meath-3"].reason
    assert_not_includes archive.checked, "history-meath-2", "a second copy is turned away without asking"
  end

  test "searches the name with a guard, towns with Ireland, and terms with no guard" do
    archive = FakeArchive.new
    FindBooks.call(MEATH, archive:, gutenberg: FakeGutenberg.new)

    name, towns, terms = archive.asked
    assert_match 'title:("Meath") OR subject:("Meath")', name
    assert_match '"County of Meath"', name
    assert_match 'title:("Trim" OR "Kells") AND (title:(Ireland OR Irish)', towns
    assert_match(/\Atitle:\("Boyne"\) AND mediatype:texts/, terms)
    assert(archive.asked.all? { |query| query.include?("date:[1700-01-01 TO 1930-12-31]") })

    phoenix_park = Target.new(key: "phoenix-park", name: "Phoenix Park", county: "Dublin", towns: [], terms: [])
    FindBooks.call(phoenix_park, archive:, gutenberg: FakeGutenberg.new)
    assert_match '("Dublin" OR "Ireland" OR "Irish")', archive.asked.last, "a place is guarded by its county"
  end

  test "searches Gutenberg's catalogue the same way, and stops at the shortlist" do
    gutenberg = FakeGutenberg.new([
      { identifier: "1", title: "Legends of Kells", author: "A", subjects: [], shelves: "Ireland" },
      { identifier: "2", title: "Kells, Victoria: a Gold Town", author: "B", subjects: [], shelves: "Australia" },
      { identifier: "3", title: "Boyne Water", author: "C", subjects: [], shelves: "" },
      { identifier: "4", title: "Tales of the Boyne", author: "D", subjects: [], shelves: "" }
    ])

    found = FindBooks.call(MEATH, archive: FakeArchive.new, gutenberg:, shortlist: 1)

    assert_equal %w[1 4 3], found.map(&:identifier), "Kells without Ireland is not found"
    assert_equal %w[shortlisted ranked ranked], found.map(&:outcome), "below the shortlist, nothing is checked"
    assert_equal "https://www.gutenberg.org/cache/epub/1/pg1.txt", found.first.text_url
  end

  test "turns away a book that is already ours, and replaces only this target's candidates" do
    book = create_book(provider: "internet_archive", provider_id: "history-meath")
    Candidate.create!(target: "wicklow", provider: "gutenberg", identifier: "9", title: "Glendalough", score: 1, rank: 1,
                      outcome: "ranked", reason: "x", source_url: "x", find_version: "test")
    archive = FakeArchive.new({ '"Meath"' => [ archive_hit("history-meath", "History of Meath") ] })

    2.times { FindBooks.call(MEATH, archive:, gutenberg: FakeGutenberg.new) }

    assert_equal "Rank 1 of 1. Already a book: #{book.slug}.", Candidate.find_by!(target: "meath").reason
    assert_equal 2, Candidate.count

    archive = FakeArchive.new({ '"Meath"' => [ archive_hit("another-scan", "A BOOK, VOL. 2"), archive_hit("vol-1", "A Book", volume: "v. 1") ] })
    Book.find_by!(slug: book.slug).update!(title: "A Book, vol. 1")
    found = FindBooks.call(MEATH, archive:, gutenberg: FakeGutenberg.new).index_by(&:identifier)
    assert_equal "Another copy of a book we have: #{book.slug}.", found["vol-1"].reason.split(". ", 2).last
    assert_no_match "copy", found["another-scan"].reason, "another volume is another book"
  end
end

require "test_helper"

class FindBooksTest < ActiveSupport::TestCase
  MEATH = Target.new(key: "meath", name: "Meath", county: nil, towns: %w[Trim Kells], terms: %w[Boyne])

  test "scores every hit by its record, and keeps those scoring enough for RankBooks" do
    archive = FakeArchive.new(
      { '"Meath"' => [ archive_hit("history-meath", "History of the County of Meath", subjects: [ "Meath (Ireland) -- History" ]),
                       archive_hit("meath-returns", "Returns of the County of Meath") ],
        '"Trim"' => [ archive_hit("trim", "Trim and its Castle"), archive_hit("trim-tales", "Trim Tales"), archive_hit("trim-only", "Trim") ] }
    )

    found = FindBooks.call(MEATH, archive:, gutenberg: FakeGutenberg.new).index_by(&:identifier)

    assert_equal 1, found["history-meath"].rank
    assert_equal "kept", found["history-meath"].outcome
    assert_equal [ "title names Meath +3", "subjects name it +1", "“history” in the title +1" ], found["history-meath"].score_reasons
    assert_equal "Rank 1 of 5. Kept for RankBooks to order: its record scores 5.", found["history-meath"].reason
    assert_equal %w[kept kept], found.values_at("trim", "trim-tales").map(&:outcome)
    assert_equal "turned_away", found["trim-only"].outcome
    assert_match "scores 2: RankBooks takes those scoring 3 or more", found["trim-only"].reason
    assert_equal(-2, found["meath-returns"].score, "Meath +3, returns −5")
    assert_empty archive.checked, "no item is checked here"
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

  test "searches Gutenberg's catalogue the same way" do
    gutenberg = FakeGutenberg.new([
      { identifier: "1", title: "Legends of Kells", author: "A", subjects: [], shelves: "Ireland" },
      { identifier: "2", title: "Kells, Victoria: a Gold Town", author: "B", subjects: [], shelves: "Australia" },
      { identifier: "3", title: "Boyne Water", author: "C", subjects: [], shelves: "" },
      { identifier: "4", title: "Tales of the Boyne", author: "D", subjects: [], shelves: "" }
    ])

    found = FindBooks.call(MEATH, archive: FakeArchive.new, gutenberg:)

    assert_equal %w[1 4 3], found.map(&:identifier), "Kells without Ireland is not found"
    assert_equal %w[kept kept turned_away], found.map(&:outcome)
    assert_equal "https://www.gutenberg.org/ebooks/1", found.first.source_url
  end

  test "turns away a book that is already ours, and replaces only this target's candidates" do
    book = create_book(provider: "internet_archive", provider_id: "history-meath")
    Candidate.create!(target: "wicklow", provider: "gutenberg", identifier: "9", title: "Glendalough", score: 1, rank: 1,
                      outcome: "kept", reason: "x", source_url: "x", find_version: "test")
    archive = FakeArchive.new({ '"Meath"' => [ archive_hit("history-meath", "History of Meath") ] })

    first = FindBooks.call(MEATH, archive:, gutenberg: FakeGutenberg.new).first
    FindBooks.call(MEATH, archive:, gutenberg: FakeGutenberg.new)

    assert_equal first.id, Candidate.find_by!(target: "meath").id, "a hit found again keeps its row"

    assert_equal "Rank 1 of 1. Already a book: #{book.slug}.", Candidate.find_by!(target: "meath").reason
    assert_equal 2, Candidate.count

    archive = FakeArchive.new({ '"Meath"' => [ archive_hit("another-scan", "A BOOK, VOL. 2"), archive_hit("vol-1", "A Book", volume: "v. 1") ] })
    Book.find_by!(slug: book.slug).update!(title: "A Book, vol. 1")
    found = FindBooks.call(MEATH, archive:, gutenberg: FakeGutenberg.new).index_by(&:identifier)
    assert_equal "Another copy of a book we have: #{book.slug}.", found["vol-1"].reason.split(". ", 2).last
    assert_no_match "copy", found["another-scan"].reason, "another volume is another book"
  end
end

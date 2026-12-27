require "test_helper"

class RankBooksTest < ActiveSupport::TestCase
  MEATH = Target.new(key: "meath", name: "Meath", county: nil, towns: %w[Trim], terms: [])
  TEXT = { restricted: false, text_url: "https://archive.org/download/x/x_djvu.txt", text_bytes: 400_000 }.freeze

  def kept(identifier, title, rank, provider: "internet_archive", outcome: "kept", volume: nil)
    Candidate.create!(target: "meath", provider:, identifier:, title:, volume:, year: 1850, score: 3, rank:, outcome:, reason: "x",
                      source_url: "https://archive.org/details/#{identifier}", find_version: "test")
  end

  def verdict(candidate, relevance = "target_specific", place_yield = "high", relevant: true)
    { id: candidate.id.to_s, relevant:, relevance:, work_type: "history", place_yield:, note: "a note" }
  end

  test "orders the kept books by the model's verdict, and shortlists the best whose text can be downloaded" do
    national = kept("national", "A History of Ireland", 1)
    lending = kept("lending", "Trim and its Castle", 2)
    best = kept("best", "History of the County of Meath", 3)
    other = kept("other", "Mabel Boyne's Diary", 4)
    low = kept("low", "Meath Hunt Sketches", 5)
    missing = kept("missing", "Navan Rambles", 6)
    gutenberg = kept("7", "Rambles in Leinster", 7, provider: "gutenberg")
    copy = kept("copy", "History of the County of Meath [microform]", 8)
    kept("away", "Returns for Meath", 9, outcome: "turned_away")
    client = FakeModel.new({ books: [ verdict(national, "national", "high"), verdict(lending, "target_specific", "medium"), verdict(best, "target_specific", "very_high"),
                                      verdict(other, "not_relevant", "low", relevant: false), verdict(low, "target_specific", "low"),
                                      verdict(gutenberg, "regional", "high"), verdict(copy, "target_specific", "very_high") ] })
    archive = FakeArchive.new({}, { "best" => TEXT, "lending" => TEXT.merge(restricted: true) })

    ranked = RankBooks.call(MEATH, client:, archive:, shortlist: 2)

    assert_equal %w[best copy lending 7 national low other missing], ranked.map { |ranking| ranking.candidate.identifier }
    assert_equal %w[shortlisted turned_away turned_away shortlisted ranked ranked turned_away failed], ranked.map(&:outcome)
    best_ranking, copy_ranking, lending_ranking, gutenberg_ranking = ranked
    assert_equal "Rank 1 of 8. Shortlisted: 400 KB of text.", best_ranking.reason
    assert_equal [ "target_specific", "very_high", "history", "a note" ], best_ranking.slice(:relevance, :place_yield, :work_type, :note).values
    assert_equal TEXT[:text_url], best_ranking.text_url
    assert_match "Another copy of the same volume ranks higher: best", copy_ranking.reason
    assert_match "A lending copy", lending_ranking.reason
    assert_equal "https://www.gutenberg.org/cache/epub/7/pg7.txt", gutenberg_ranking.text_url
    assert_match "not about County Meath", ranked[-2].reason
    assert_match "The model gave no verdict for it.", ranked.last.reason
    assert_equal %w[best lending], archive.checked, "nothing below the shortlist is checked"
    assert ranked.all?(&:llm_call_id)
  end

  test "asks about the target in the system prompt, and sends each book's record" do
    book = kept("book", "History of the County of Meath", 1)
    client = FakeModel.new({ books: [ verdict(book) ] })

    RankBooks.call(MEATH, client:, archive: FakeArchive.new({}, { "book" => TEXT }))

    system, prompt = LlmCall.last.request["messages"].map { |message| message["content"] }
    assert_match "ordering candidate books for County Meath", system
    assert_includes prompt, "#{book.id} | 1850 | - | History of the County of Meath | ? | "
    assert_match "Phoenix Park, County Dublin", RankBooks.new(Target.new(key: "phoenix-park", name: "Phoenix Park", county: "Dublin", towns: [], terms: [])).system
  end

  test "saves a failed verdict for each book when the model call fails, and replaces only this target's rankings" do
    book = kept("book", "History of the County of Meath", 1)
    failed_call = LlmCall.create!(purpose: "rank", model: "fake", request: {}, error: "output reached max_tokens=16000")
    client = FakeModel.new(*[ OpenRouter::Error.new("output reached max_tokens=16000", failed_call) ] * 2)

    2.times { RankBooks.call(MEATH, client:, archive: FakeArchive.new) }

    ranking = Ranking.find_by!(candidate: book)
    assert_equal "failed", ranking.outcome
    assert_equal "Rank 1 of 1. The model's verdict failed: output reached max_tokens=16000", ranking.reason
    assert_equal failed_call.id, ranking.llm_call_id
    assert_equal 1, Ranking.count

    assert_raises(OpenRouter::Error) { RankBooks.call(MEATH, client: FakeModel.new(OpenRouter::Error.new("daily LLM budget reached")), archive: FakeArchive.new) }
  end

  test "takes two volumes of a work at most, turns away an unnumbered copy, and keeps verdicts for next time" do
    books = [ *(1..3).map { |n| kept("vol#{n}", "Journal of the Kildare Society", n, volume: "v.#{n}") },
              kept("unnumbered", "Journal of the Kildare Society", 4), kept("other", "On the Curragh of Kildare", 5) ]
    archive = FakeArchive.new({}, books.to_h { |book| [ book.identifier, TEXT ] })

    ranked = RankBooks.call(MEATH, client: FakeModel.new({ books: books.map { |book| verdict(book) } }), archive:, shortlist: 5)

    by_book = ranked.index_by { |ranking| ranking.candidate.identifier }
    assert_equal %w[shortlisted shortlisted ranked turned_away shortlisted], by_book.values_at(*books.map(&:identifier)).map(&:outcome)
    assert_match "2 volumes of this work are shortlisted already", by_book["vol3"].reason
    assert_match "Its volume is not given, and vol1 of the same work ranks higher", by_book["unnumbered"].reason

    calls = LlmCall.count
    again = RankBooks.call(MEATH, client: FakeModel.new, archive:, shortlist: 5)
    assert_equal calls, LlmCall.count, "a book judged before is not asked about again"
    assert_equal ranked.map(&:outcome), again.map(&:outcome)
    assert_equal ranked.map(&:llm_call_id), again.map(&:llm_call_id)
  end

  test "says when the library has the same work and one of the two gives no volume" do
    create_book(title: "The history of Drogheda, with its environs, vol. 1", slug: "drogheda-1")
    create_book(title: "The history of Drogheda, with its environs, vol. 2", slug: "drogheda-2")
    books = [ kept("bound-as-one", "The history of Drogheda [microform] : with its environs", 1),
              kept("vol3", "The history of Drogheda, with its environs", 2, volume: "v. 3") ]
    archive = FakeArchive.new({}, books.to_h { |book| [ book.identifier, TEXT ] })

    by_book = RankBooks.call(MEATH, client: FakeModel.new({ books: books.map { |book| verdict(book) } }), archive:).index_by { |ranking| ranking.candidate.identifier }

    assert_equal %w[shortlisted shortlisted], by_book.values.map(&:outcome), "said, not turned away: it may be a volume we lack"
    assert_match "We have the same work: drogheda-1, drogheda-2. Check it is not a copy before fetching.", by_book["bound-as-one"].reason
    assert_no_match "same work", by_book["vol3"].reason, "a numbered volume we lack is another book"
  end
end

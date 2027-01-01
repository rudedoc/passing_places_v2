# The figures for the public "how it works" page: what each step keeps, and
# what it lets go and why, from the books to the stories on the map. Each
# section counts in its own unit (books, passages, stories, places), and a
# story stage counts only the stories that passed every stage before it, so the
# last is Story.published.
class Funnel
  Section = Data.define(:unit, :title, :intro, :stages)
  Stage = Data.define(:title, :about, :count, :of, :dropped) do # dropped: { "why" => how many }
    def kept_share = of && of.positive? ? count.fdiv(of) : 1.0
  end

  def sections = [ books, passages, stories, places ]

  def books
    all = Book.includes(:measurement).to_a
    cleared = all.select(&:cleared?)
    free = cleared.select { |book| book.rights_status == "public_release" }
    by_decision = cleared.count(&:read_by_decision?)
    Section.new("book", "The books", "Old books about Irish places, from Project Gutenberg and the Internet Archive.", [
      Stage.new("Chosen", "About #{number((Book.sum('length(text)') / 6).round(-4))} words in all, published #{all.filter_map(&:published_year).minmax.uniq.join(' to ')}.",
                all.size, nil, {}),
      Stage.new("Fit to read", "Each text is measured before anything is spent on it: unknown words, garbled print, broken lines and paragraphs." \
                               "#{" #{by_decision} failed a check and are read for a reason that is written down." if by_decision.positive?}",
                cleared.size, all.size, { "failed a check, with no reason to read it anyway" => all.size - cleared.size }),
      Stage.new("Free to publish", "Each book's rights are checked: being on the web is not enough.", free.size, cleared.size,
                { "still in copyright: read for research, never shown" => cleared.size - free.size })
    ])
  end

  def passages
    split = Passage.count
    prose = Passage.prose.count
    read = Extraction.read.count
    told = Extraction.read.joins(:stories).distinct.count
    Section.new("passage", "The passages", "Each book is cut into passages of whole paragraphs, about 4,000 characters, never across a heading.", [
      Stage.new("Cut into passages", "Every passage keeps its place in the book, so each story can be traced back to its words.", split, nil, {}),
      Stage.new("Prose", "Contents pages and indexes are set aside.", prose, split, { "contents and indexes" => split - prose }),
      Stage.new("Read so far", "A language model reads each passage for stories that happen at a place. A sample spread evenly through each book is read first.",
                read, prose, { "not read yet" => prose - read }),
      Stage.new("Told a story", "Scenery, ownership and a family's history are not stories here. A passage without one gives none: nothing is made up.",
                told, read, { "no story in it" => read - told })
    ])
  end

  def stories
    all = Story.joins(:book).left_joins(lookup: { choice: { pin: :landmark } })
    quoted = all.where(quote_found: true)
    named = quoted.where(lookups: { status: %w[found not_found] })
    known = named.where(lookups: { status: "found" })
    chosen = known.where.not(choices: { logainm_id: nil })
    on_map = "pins.latitude IS NOT NULL OR landmarks.outcome = 'found'"
    pinned = chosen.where(on_map)
    shown = pinned.where(books: { rights_status: "public_release" })
    trusted = Story.trusted
    thin = trusted.joins(:rating).where(ratings: { outcome: "rated", band: ...Rating::LEAST }).group("ratings.band").count
    told = Story.published.count
    Section.new("story", "The stories", "Something that happened, or is told as having happened, at a place.", [
      Stage.new("Found", "Each story comes with a quote from the passage and the book's own words for where it happened.", all.count, nil, {}),
      Stage.new("Quote in the book", "The quote is looked for, word for word. A model can tidy a sentence; a tidied quote is not the book's.",
                quoted.count, all.count, { "quote not found word for word" => all.count - quoted.count }),
      Stage.new("Place named in the book", "A place name counts only if it is in the book: one the model knows but the book does not say is not looked up.",
                named.count, quoted.count, reasons(quoted.where.not(lookups: { status: %w[found not_found] }), "lookups.status",
                                                   "no_name" => "no place named", "name_not_in_text" => "the name is not in the book's words",
                                                   "in_index" => "read from an index or a chapter's contents, not the book's prose",
                                                   "in_register" => "a line of a register (a day, a parish, a count), not a story")),
      Stage.new("Found in Logainm", "Logainm, the Placenames Database of Ireland, says where each place is.",
                known.count, named.count, { "no place of that name in Logainm" => named.count - known.count }),
      Stage.new("One place chosen", "Many names belong to several places. One is chosen only when the book settles which.",
                chosen.count, known.count, reasons(known.where(choices: { logainm_id: nil }), "choices.rule",
                                                   "ambiguous" => "several places of that name, and the book does not say which",
                                                   "outside_book_area" => "the places of that name lie outside the book's area, and none is a city, town or county",
                                                   "not_found" => "no place of that name was left to choose",
                                                   "named_after" => "only a street named after the place was left",
                                                   "larger_unsaid" => "only the larger place is known, a town the book's words for where do not name")),
      Stage.new("Placed", "A story is placed no more precisely than its place: a castle is a spot, a townland a circle. A building the book names is a spot, even in a county.",
                pinned.count, chosen.count, reasons(chosen.where.not(on_map), "pins.precision",
                                                    "county" => "a county, province or diocese, and no building the book names found in it: one point would claim too much",
                                                    "line" => "a river or canal: one point would claim too much",
                                                    "street" => "Logainm has no point for the street")),
      Stage.new("Free to publish", "Only stories from books free to publish.", shown.count, pinned.count,
                { "from a book still in copyright" => pinned.count - shown.count }),
      Stage.new("Checked", "Each story is judged, from its passage, for whether it was put in the right place.", trusted.count, shown.count,
                { "judged in the wrong place, or doubtful" => shown.count - trusted.count }),
      Stage.new("On the map", "Each story is rated for how worth telling it is to someone driving past. The thin ones are left out.", told, trusted.count,
                { "a dry record: routine business, and nothing more told" => thin[2].to_i, "not a story: a list line, or a description in which nothing happens" => thin[1].to_i,
                  "not rated yet" => trusted.count - told - thin.values.sum })
    ])
  end

  def places
    per_place = Story.published.joins(:choice).group("choices.logainm_id").count
    ids = per_place.keys
    described = WikidataEntry.where(logainm_id: ids, status: "found").count
    busiest_id, most = per_place.max_by { |_, count| count }
    busiest = busiest_id && "#{Place.find_by(logainm_id: busiest_id)&.name} holds the most stories: #{most}."
    Section.new("place", "The places", "Where the stories on the map happened.", [
      Stage.new("On the map", busiest, ids.size, nil, {}),
      Stage.new("Described", "Wikidata adds a line about it and, where it has them, a picture and a Wikipedia article. It is matched by the place's Logainm number, never by its name.",
                described, ids.size, { "no Wikidata entry gives its Logainm number" => ids.size - described })
    ])
  end

  # The next books: found by their catalogue records, ordered by a model, not read yet.
  def next_books
    hits = Candidate.count
    kept = Candidate.where(outcome: "kept").count
    relevant = Ranking.where(relevant: true).count
    shortlisted = Ranking.where(outcome: "shortlisted").count
    targets = Candidate.distinct.order(:target).pluck(:target).map(&:titleize).to_sentence(last_word_connector: " and ")
    Section.new("book", "The next books", "Searching for more books about #{targets}.", [
      Stage.new("Catalogue records", "The Internet Archive's and Project Gutenberg's catalogues, searched for each county and its towns.", hits, nil, {}),
      Stage.new("Kept by their record", "The title or subjects name the county and sound like history, antiquities or travel, not a report, a sermon or a poem.",
                kept, hits, { "turned away by their record, or a copy of a book already here" => hits - kept }),
      Stage.new("About the county", "A model reads each record and judges whether the book is about the county, and how many stories it may hold.",
                relevant, kept, { "judged not about the county" => kept - relevant }),
      Stage.new("Shortlisted", "The best of them with text to download, two volumes of a work at most. Next: a sample of each is read.",
                shortlisted, relevant, { "below the shortlist, lending copies, short texts and second copies" => relevant - shortlisted })
    ])
  end

  private

  def reasons(scope, column, words) = scope.group(column).count.transform_keys { |key| words.fetch(key, key.to_s.tr("_", " ")) }

  def number(value) = ActiveSupport::NumberHelper.number_to_delimited(value)
end

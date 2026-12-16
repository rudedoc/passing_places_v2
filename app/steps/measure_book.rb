# Step 2 of 8. Measures a book's loaded text before any money is spent on it.
#
# Gates say whether the text is fit to read. A book over any limit fails, and
# pipeline:extract will not read it unless forced. The limits sit above all 23
# proofread Gutenberg books, so a failure means OCR damage, a loader that left
# the page's furniture behind, or (for unknown words) much Latin or old spelling.
#
# Signals say whether the book is worth reading for this project. They are shown
# and used to choose books, and block nothing.
class MeasureBook
  VERSION = "measure-v3"
  FOCUS = %w[Dublin Meath].freeze

  METRICS = {
    "unknown_words" => { gate: 3.0, unit: "%", about: "ordinary lowercase words in neither the dictionary nor the proofread books' vocabulary: misreads, and also Latin, dialect and old spellings" },
    "garbled" => { gate: 3.0, unit: "per 1,000 words", about: "OCR misreadings such as “tlie” and “wliich”, and stray marks such as ^ \\ ■ „" },
    "split_words" => { gate: 1.0, unit: "per 1,000 words", about: "words broken at a line end and never joined: “an- cient”" },
    "page_furniture" => { gate: 30.0, unit: "per 100,000 characters", about: "page numbers and running heads left among the paragraphs" },
    "broken_paragraphs" => { gate: 3.0, unit: "%", about: "paragraphs that start in lowercase: cut in two by a page break, footnote or caption" },
    "place_names" => { unit: "per 1,000 words", about: "mentions of Logainm's administrative names: townlands, parishes, towns, baronies, counties" },
    "namesakes" => { unit: "%", about: "of those mentions, names that exist in more than one county" },
    "focus" => { unit: "%", about: "of those mentions, names that exist in #{FOCUS.join(' or ')}" }
  }.freeze

  OCR_WORDS = /\b(tlie|tliat|tliis|tliey|tlieir|wliich|wlien|wliere|wliat|liis|liim|liave|tbe|tbat|wbich|aud|thc)\b/
  # Marks print uses, and transcribers too: = for bold, | + × for tables.
  STRAY_MARK = /[^\p{L}\p{N}\p{Space}.,;:'"’‘“”()\[\]\-!?&_*—–$£\/%§†‡°=|+×·]/
  LETTERS_AND_DIGITS = /\b\p{L}+\d+\p{L}*\b/

  def self.call(book, dictionary: Dictionary.default, place_names: PlaceNames.default) = new(book, dictionary, place_names).call

  def initialize(book, dictionary, place_names)
    @book = book
    @text = book.text.to_s
    @dictionary = dictionary
    @place_names = place_names
  end

  def call
    raise ArgumentError, "#{@book.slug} is not loaded" if @text.empty?

    metrics, evidence = measure
    failures = METRICS.filter_map do |name, metric|
      "#{name} #{metrics[name].round(2)} is over #{metric[:gate]} #{metric[:unit]}" if metric[:gate] && metrics[name] > metric[:gate]
    end
    Measurement.where(book: @book).delete_all
    Measurement.create!(book: @book, text_sha256: Digest::SHA256.hexdigest(@text), metrics:, evidence:,
                        passed: failures.empty?, failures:, measure_version: VERSION)
  end

  private

  def measure
    words = @text.scan(/\p{L}+/).size.nonzero? || 1
    lowercase = @text.scan(/(?<![\p{L}'’-])[a-z]{4,}(?![\p{L}'’-])/)
    unknown = lowercase.reject { |word| @dictionary.known?(word) }
    garbled = @text.scan(OCR_WORDS).flatten + @text.scan(STRAY_MARK) + @text.scan(LETTERS_AND_DIGITS)
    split = @text.scan(/\b\p{Ll}+- \p{Ll}+\b/)
    furniture = page_furniture
    paragraphs = @text.split("\n\n")
    broken = paragraphs.select { |paragraph| paragraph.match?(/\A\p{Ll}/) }
    places = @place_names.mentions(@text, dictionary: @dictionary)
    namesakes = places.select { |name| @place_names.counties(name).size > 1 }
    focus = places.select { |name| @place_names.counties(name).intersect?(FOCUS) }

    metrics = {
      "unknown_words" => percent(unknown.size, lowercase.size),
      "garbled" => 1000.0 * garbled.size / words,
      "split_words" => 1000.0 * split.size / words,
      "page_furniture" => 100_000.0 * furniture.size / @text.length,
      "broken_paragraphs" => percent(broken.size, paragraphs.size),
      "place_names" => 1000.0 * places.size / words,
      "namesakes" => percent(namesakes.size, places.size),
      "focus" => percent(focus.size, places.size)
    }
    evidence = {
      "unknown_words" => commonest(unknown), "garbled" => commonest(garbled), "split_words" => commonest(split),
      "page_furniture" => commonest(furniture), "broken_paragraphs" => commonest(broken.map { |paragraph| paragraph.first(50) }),
      "place_names" => commonest(places),
      "namesakes" => commonest(namesakes).map { |name, count| [ "#{name} (#{@place_names.counties(name).size} counties)", count ] },
      "focus" => commonest(focus)
    }
    [ metrics.transform_values { |value| value.round(2) }, evidence ]
  end

  # Paragraphs that are only a page number, and short paragraphs repeated five or
  # more times (running heads such as "TRIM CASTLE.").
  def page_furniture
    paragraphs = @text.split("\n\n").map(&:strip)
    numbers = paragraphs.select { |paragraph| paragraph.match?(/\A\d{1,3}\z/) }
    repeated = paragraphs.select { |paragraph| paragraph.length <= 40 && paragraph.match?(/\p{L}/) && !paragraph.start_with?("[") }
                         .tally.select { |_, count| count >= 5 }
    numbers + repeated.flat_map { |paragraph, count| [ paragraph ] * count }
  end

  def percent(part, whole) = whole.zero? ? 0.0 : 100.0 * part / whole

  def commonest(items, limit = 30) = items.tally.sort_by { |item, count| [ -count, item ] }.first(limit)
end

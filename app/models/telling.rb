# What the phone says of a story (Encounter): where it is, no closer than its mark; then
# the story's summary, unless the book's own words already say most of it; then the book's
# words: not the quote as the model cut it, which may start or stop mid-sentence, but the
# whole sentences of the book it sits in. Those are mended of the scan's stray marks (spaces
# before punctuation, carets, bars, footnote stars) and, once MendStories has read them, of
# the scanner's misreadings ("tlie" for "the"); never reworded.
#
# A story is not spoken when those sentences are too long to listen to, or hold a word the
# dictionary does not know: a misreading ("tlie"), an old spelling ("theire") or Irish,
# which a voice reads badly. It stays on the map.
class Telling
  LONGEST = 150   # the most words of the book's the phone will say: a minute's speaking, as v1 allowed
  REPEATS = 0.3   # past this share of the summary's words in the book's, the summary is not said
  # Words that end with a full stop inside a sentence, besides a single letter (an initial,
  # "p."): titles, abbreviated names, numerals.
  SHORT = %w[st sts rev revd dr mr mrs messrs fr br ven hon rt capt col gen lieut sergt esq bart
             bp abp co no nos vol pp viz ibid cf pat wm jas thos chas geo edw robt jno ii iii iv vi vii viii ix xi xii].to_set.freeze
  ENDS = /[.!?]["”’)\]*†‡]*\s+(?=["“‘(\[*†‡]?[\p{Lu}\d])|\n[ \t]*\n\s*/
  STOP = %w[the and was were his her their its she they that this which with for from had has have not but are].to_set.freeze

  attr_reader :story

  # mended: false for the book's sentences as scanned, which MendStories reads.
  def initialize(story, dictionary: Dictionary.default, mended: true)
    @story, @dictionary, @mended = story, dictionary, mended
  end

  # The words of a text the dictionary does not know, besides names (a capital) and words of
  # one or two letters.
  def self.unknown(text, dictionary)
    text.to_s.scan(/\p{L}+/).reject { |word| word.size < 3 || word.match?(/\A\p{Lu}/) || dictionary.known?(word) }.uniq
  end

  # Why the phone may not say it; nil when it may.
  def why_not
    return "the book's words not found in its passage" unless range
    return "too long to say (#{number_of_words} words of the book's)" unless fits?

    "a word the dictionary does not know (#{unknown.first(3).join(', ')})" if unknown.any?
  end

  # The book's sentences are found and short enough to say, whatever their words.
  def fits? = range.present? && number_of_words <= LONGEST

  def text(lead_in)
    [ "#{lead_in} #{where}.", (summary unless repeats?), "#{said} “#{sentences}”" ].compact.join(" ")
  end

  # What the phone says of the book: its sentences as MendStories corrected them, once it has
  # read them; the book's own until then.
  def sentences = mending ? mending.text : book_sentences

  # The book's whole sentences around the quote, from the end of the sentence before to the
  # end of its own (or a paragraph's start and end), mended of the scan's stray marks.
  def book_sentences
    @book_sentences ||= range && begin
      from = ends.select { |at| at <= range.first }.max || 0
      to = ends.find { |at| at > range.last } || passage.size
      passage[from...to].gsub(/[\^|~\\*†‡]/, "").gsub(/\s+/, " ").gsub(/\s+(?=[;:,.!?])/, "").strip
    end
  end

  def number_of_words = sentences.split.size

  # The words nobody vouched for: once MendStories has read the sentences, those it left
  # unknown; until then, those the dictionary does not know.
  def unknown
    @unknown ||= mending ? mending.unknown : self.class.unknown(sentences, @dictionary)
  end

  # MendStories' reading of these very sentences, if it has read them: not one of sentences
  # since changed, by the passage or by how they are found.
  def mending
    return @mending if defined?(@mending)

    read = story.mending if @mended
    @mending = (read if read&.read? && read.original == book_sentences)
  end

  def summary = story.summary.to_s.strip.presence

  # Most of the summary's words are in the book's sentences, so it says the same thing.
  def repeats?
    said = content(summary)
    said.any? && (said & content(sentences)).size > said.size * REPEATS
  end

  private

  def passage = story.passage.text

  def range
    return @range if defined?(@range)

    @range = TextMatch.quote_range(story.quote, passage)
  end

  # Where each sentence of the passage starts, but not after a title or an initial.
  def ends
    @ends ||= passage.enum_for(:scan, ENDS).filter_map do
      match = Regexp.last_match
      word = passage[...match.begin(0)][/(\p{L}+)\z/, 1].to_s
      match.end(0) unless passage[match.begin(0)] == "." && (word.size == 1 || SHORT.include?(word.downcase))
    end
  end

  def where
    CGI.unescapeHTML(ApplicationController.helpers.where_words(story, link: false).to_str).sub(/\A\p{Lu}/, &:downcase)
  end

  def said
    book = story.book
    return "As #{book.author} wrote in #{book.published_year}:" if book.author.present? && !book.author.match?(/anonymous/i)

    "As #{ApplicationController.helpers.short_title(book)} has it:"
  end

  def content(text) = text.to_s.downcase.scan(/\p{L}+/).reject { |word| word.size < 3 || STOP.include?(word) }.to_set
end

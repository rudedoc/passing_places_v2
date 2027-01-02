# What the phone says of a story (Encounter): where it is, no closer than its mark; then
# the story's summary, unless the book's own words already say most of it and do not leave
# out who it is of ("He died at Oldbridge"); then the book, its author and year; then its
# words, as the story's page shows them: the sentences that tell the story whole, where
# ChooseStretch has chosen them; until then those the quote sits in, whole, not as the model
# cut it, which may start or stop mid-sentence. Those are mended of
# the scan's stray marks (spaces before punctuation, carets, bars, footnote marks, quotation
# marks that do not pair: Punctuation) and, once MendStories has read them, of the scanner's
# misreadings ("tlie" for "the"); never reworded.
#
# It is the same wherever the traveller is, so that it can be recorded once; which way the
# place lies is on the phone's screen. What it said of that until encounter-v8 is in FINDINGS.
#
# A story is not spoken when those sentences are too long to listen to, hold a word the
# dictionary does not know: a misreading ("tlie"), an old spelling ("theire") or Irish,
# which a voice reads badly; or letters or signs no voice can say. It stays on the map. Where
# the sentences chosen hold such a word outside the quote's own, only those next to the quote
# that are free of it are said, so that a longer telling never silences a story.
class Telling
  LONGEST = 150   # the most words of the book's the phone will say around a quote: a minute's speaking, as v1 allowed (Stretch::LONGEST of a stretch)
  REPEATS = 0.3   # past this share of the summary's words in the book's, the summary is not said
  # Words that end with a full stop inside a sentence, besides a single letter (an initial,
  # "p."): titles, abbreviated names, numerals.
  SHORT = %w[st sts rev revd dr mr mrs messrs fr br ven hon rt capt col gen lieut sergt esq bart
             bp abp co no nos vol pp viz ibid cf pat wm jas thos chas geo edw robt jno ii iii iv vi vii viii ix xi xii].to_set.freeze
  ENDS = /[.!?]["”’)\]*†‡]*\s+(?=["“‘(\[*†‡]?[\p{Lu}\d])|\n[ \t]*\n\s*/
  STOP = %w[the and was were his her their its she they that this which with for from had has have not but are].to_set.freeze

  STRAY = /[\^|~\\*†‡]/ # the scan's stray marks
  # A footnote's mark after a stop: a dagger the scanner read as a letter ("no traces.t"), a
  # section mark, or a number ("Kilkenny.1"); or one in brackets before a stop ("in 1806
  # (1).") or opening the note itself ("(2) A headstone").
  NOTE = /(?<=[\p{L}\p{N}"”’])\s?\((?:\d{1,2}|[a-z]{1,2})\)(?=[.,;:]|\z)|\A\(\d{1,2}\)\s+(?=\p{Lu})|(?<=\p{Ll}{2}[.,;:!?]|\p{Ll}{2}[.!?]["”’])(?:(?:\s?[tfJj§])+|(?<=\p{Ll}{3}.|\p{Ll}{3}..)\d{1,2})(?=\s|["”’]|\z)/
  PRONOUN = /\b(?:he|she|his|her|him|they|their)\b/i
  OPENING = 7 # words: a pronoun with no more than these before it, and no name, is of someone not named
  MONTHS = Date::MONTHNAMES.compact.map(&:downcase).freeze

  attr_reader :story

  # mended: false for the book's sentences as scanned, which MendStories reads. whole: false
  # for those around the quote, whatever ChooseStretch chose: what it chooses from.
  def initialize(story, dictionary: Dictionary.default, mended: true, whole: true)
    @story, @dictionary, @mended, @whole = story, dictionary, mended, whole
  end

  # The words of a text the dictionary does not know, besides names (a capital) and words of
  # one or two letters.
  def self.unknown(text, dictionary)
    text.to_s.scan(/\p{L}+/).reject { |word| word.size < 3 || word.match?(/\A\p{Lu}/) || dictionary.known?(word) }.uniq
  end

  # Why the phone may not say it; nil when it may.
  def why_not
    why_unfit || ("letters or signs no voice can say (#{garbled.join(', ')})" if garbled.any?)
  end

  # Why its sentences are not to be said, nor rated (RateStories), whatever their marks.
  def why_unfit
    return "the book's words not found in its passage" unless range
    return "too long to say (#{number_of_words} words of the book's)" unless fits?

    "a word the dictionary does not know (#{unknown.first(3).join(', ')})" if unknown.any?
  end

  def garbled = @garbled ||= Punctuation.garbled(words)

  # The book's sentences are found and short enough to say, whatever their words.
  def fits? = range.present? && number_of_words <= (stretch ? Stretch::LONGEST : LONGEST)

  # What is said first: where it is.
  def opening = "#{where}."

  def text = [ opening, (summary if summary_said?), "#{story.book.spoken_credit} #{quoted(words)}" ].compact.join(" ")

  # Words in quotation marks, those inside them made single.
  def quoted(words) = "“#{words.tr('“”', '‘’')}”"

  # The book's words as said and shown: its sentences without the marks of its footnotes,
  # their punctuation put right. Done here, not in the sentences, so that what MendStories
  # read and RateStories rated stands.
  def words = sentences && Punctuation.tidy(sentences.gsub(NOTE, ""))

  # What the story's page quotes: those words, or the model's cut of them when they run too long.
  def shown = fits? ? words : Punctuation.tidy(tidy(story.quote).gsub(NOTE, ""))

  # Where in the passage what is shown runs.
  def shown_range
    return range unless fits?

    from, to = said.first.begin, said.last.end
    from..(from + passage[from...to].rstrip.size - 1)
  end

  # What the phone says of the book: its sentences as MendStories corrected them, once it has
  # read them; the book's own until then.
  def sentences
    return mending ? mending.text : book_sentences unless said.size < pieces.size

    @sentences ||= said.map { |piece| mended(tidy(passage[piece])) }.join(" ")
  end

  # The sentences ChooseStretch chose, if they still hold the quote.
  def stretch
    return @stretch if defined?(@stretch)

    chosen = story.stretch if @whole && range
    @stretch = (chosen if chosen&.chosen? && chosen.starts_at <= range.first && range.last < chosen.ends_at && chosen.ends_at <= passage.size)
  end

  # Whether more is said of it than the sentences the quote sits in.
  def whole? = stretch.present? && said.size > pieces.count { |piece| own?(piece) }

  # Where each sentence of the passage runs; the numbers, from 1, of those the quote sits in
  # (nil when it is not found); and each with its number, as ChooseStretch is shown them.
  def sentence_spans = @sentence_spans ||= [ 0, *ends ].uniq.select { |at| at < passage.size }.sort.then { |starts| starts.zip([ *starts.drop(1), passage.size ]).map { |from, to| from...to } }
  def heart = range && sentence_spans.each_with_index.filter_map { |piece, index| index + 1 if own?(piece) }
  def numbered = @numbered ||= sentence_spans.each_with_index.map { |piece, index| [ index + 1, tidy(passage[piece]) ] }

  # The stretch's sentences, or the book's whole sentences around the quote, from the end of the
  # sentence before to the end of its own (or a paragraph's start and end), mended of the scan's stray marks.
  def book_sentences
    @book_sentences ||= range && tidy(passage[span])
  end

  def number_of_words = sentences.split.size

  # The words nobody vouched for: once MendStories has read the sentences, those it left
  # unknown; until then, those the dictionary does not know.
  def unknown
    @unknown ||= mending ? mending.unknown.select { |word| sentences.include?(word) } : self.class.unknown(sentences, @dictionary)
  end

  # MendStories' reading of these very sentences, if it has read them: not one of sentences
  # since changed, by the passage or by how they are found.
  def mending
    return @mending if defined?(@mending)

    read = story.mending if @mended
    @mending = (read if read&.read? && read.original == book_sentences)
  end

  def summary = story.summary.to_s.strip.presence

  # A story told whole needs no summary, which would give away its end, unless it does not
  # say whom it is of.
  def summary_said?
    return false if summary.blank?

    whole? ? !stretch.named || said.first != pieces.first || unnamed? : !repeats? || unnamed?
  end

  # Most of the summary's words are in the book's sentences, so it says the same thing.
  def repeats?
    said = content(summary)
    said.any? && (said & content(sentences)).size > said.size * REPEATS
  end

  # The book's words open with "he" or "they" and no name before it, and the summary has a
  # name they lack, besides the place's.
  def unnamed?
    before, pronoun, = words.to_s.partition(PRONOUN)
    place = names("#{where} #{story.place_name} #{story.within}")
    pronoun.present? && before.split.size <= OPENING && (names(before) - place).empty? && (names(summary) - names(words) - place).any?
  end

  private

  def passage = story.passage.text

  def range
    return @range if defined?(@range)

    @range = TextMatch.quote_range(story.quote, passage)
  end

  # Where the sentences run in the passage.
  def span
    @span ||= stretch ? stretch.span : (ends.select { |at| at <= range.first }.max || 0)...(ends.find { |at| at > range.last } || passage.size)
  end

  # The sentences of the span, each where it runs; and those said: all, unless one outside the
  # quote's own holds a word nobody vouched for, or a sign no voice can say. Then those between
  # such sentences that hold the quote.
  def pieces = @pieces ||= stretch ? sentence_spans.select { |piece| piece.begin >= span.begin && piece.end <= span.end } : [ span ]

  def said
    return @said if defined?(@said)
    return @said = pieces unless @mended && pieces.size > 1

    first, last = pieces.index { |piece| own?(piece) }, pieces.rindex { |piece| own?(piece) }
    first -= 1 while first.positive? && sayable?(pieces[first - 1])
    last += 1 while last < pieces.size - 1 && sayable?(pieces[last + 1])
    @said = pieces[first..last]
  end

  def own?(piece) = piece.begin <= range.last && piece.end > range.first

  def sayable?(piece)
    text = mended(tidy(passage[piece]))
    unvouched = mending ? mending.unknown & text.scan(/\p{L}+/) : self.class.unknown(text, @dictionary)
    unvouched.empty? && Punctuation.garbled(Punctuation.tidy(text.gsub(NOTE, ""))).empty?
  end

  # A sentence with the corrections MendStories made.
  def mended(text) = mending ? mending.made.reduce(text) { |said, fix| said.gsub(Correction.pattern(fix["misread"]), fix["correction"]) } : text

  def tidy(text) = text.to_s.gsub(STRAY, "").gsub(/\s+/, " ").gsub(/\s+(?=[;:,.!?])/, "").strip

  # The words of a text that are only names: a capital, and not a word of the dictionary.
  def names(text)
    text.to_s.gsub(/['’]s\b/, "").scan(/\p{Lu}[\p{L}'’]+/).reject { |word| @dictionary.common?(word) }.map(&:downcase).uniq - MONTHS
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
    CGI.unescapeHTML(ApplicationController.helpers.where_words(story, link: false).to_str)
  end

  def content(text) = text.to_s.downcase.scan(/\p{L}+/).reject { |word| word.size < 3 || STOP.include?(word) }.to_set
end

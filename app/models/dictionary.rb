# English words, for telling a misread word from a real one. Two lists:
#
# - Webster's Second (vendor/words.txt, 235,976 words: macOS's /usr/share/dict/words, out
#   of copyright, kept here because the server has none), which lacks most inflections
#   and British spellings;
# - config/vocabulary.txt: every lowercase word that at least two of the
#   proofread Gutenberg books use ("feet", "held", "colour", "neighbourhood").
#   One book's misprints stay out, and so do the scans' misreadings.
#
# A word also counts as known through its plain form: "carved", "incurred", "felonies",
# "busiest", "pleasantest", "highwaymen", "bivouacked". The comparative forms only for
# longer words, so that a scan's fragment ("ther", "ver") is not taken for one.
class Dictionary
  SYSTEM = Rails.root.join("vendor/words.txt")
  VOCABULARY = Rails.root.join("config/vocabulary.txt")
  MIN_BOOKS = 2

  def self.default
    @default ||= new(File.readlines(SYSTEM, chomp: true) + File.readlines(VOCABULARY, chomp: true).reject { |line| line.start_with?("#") })
  end

  # The lowercase words that at least MIN_BOOKS of the texts use, sorted.
  def self.vocabulary(texts)
    texts.flat_map { |text| text.scan(/(?<!\p{L})[a-z]+(?!\p{L})/).uniq }.tally.select { |_, books| books >= MIN_BOOKS }.keys.sort
  end

  def initialize(words)
    @words = words.map(&:downcase).to_set
    @common = words.grep(/\A\p{Ll}/).to_set
  end

  COMPARED = 6 # letters: the shortest word whose -er or -est is taken off

  def known?(word)
    word = word.downcase
    forms(word).any? { |form| @words.include?(form) }
  end

  # Known as a word, not only as a name ("high" and "friary", not "Brigid").
  def common?(word) = forms(word.downcase).any? { |form| @common.include?(form) }

  private

  def forms(word)
    forms = [ word, word.sub(/s\z/, ""), word.sub(/(ed|es|ing|ly)\z/, ""), word.sub(/(ed|ing)\z/, "e"), word.sub(/(\p{L})\1(ed|ing)\z/, '\1'),
              word.sub(/i(es|ed|er|est)\z/, "y"), word.sub(/men\z/, "man"), word.sub(/ck(ed|ing)\z/, "c") ]
    return forms if word.size < COMPARED

    forms + [ word.sub(/(er|est)\z/, ""), word.sub(/(er|est)\z/, "e"), word.sub(/(\p{L})\1(er|est)\z/, '\1') ]
  end
end

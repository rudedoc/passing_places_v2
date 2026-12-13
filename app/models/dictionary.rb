# English words, for telling a misread word from a real one. Two lists:
#
# - the system's (/usr/share/dict/words: Webster's Second, 235,976 words), which
#   lacks most inflections and British spellings;
# - config/vocabulary.txt: every lowercase word that at least two of the
#   proofread Gutenberg books use ("feet", "held", "colour", "neighbourhood").
#   One book's misprints stay out, and so do the scans' misreadings.
#
# A word also counts as known through its plain form ("carved", "incurred").
class Dictionary
  SYSTEM = "/usr/share/dict/words".freeze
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
  end

  def known?(word)
    word = word.downcase
    [ word, word.sub(/s\z/, ""), word.sub(/(ed|es|ing|ly)\z/, ""), word.sub(/(ed|ing)\z/, "e"), word.sub(/(\p{L})\1(ed|ing)\z/, '\1') ]
      .any? { |form| @words.include?(form) }
  end
end

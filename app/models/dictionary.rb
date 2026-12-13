# English words, for telling a misread word from a real one. The default list is
# the system's (/usr/share/dict/words: Webster's Second, 235,976 words). It lacks
# many inflections, so a word also counts as known through its plain form
# ("stones", "carved", "carving", "incurred").
class Dictionary
  PATH = "/usr/share/dict/words".freeze

  def self.default = @default ||= new(File.readlines(PATH, chomp: true))

  def initialize(words)
    @words = words.map(&:downcase).to_set
  end

  def known?(word)
    word = word.downcase
    [ word, word.sub(/s\z/, ""), word.sub(/(ed|es|ing|ly)\z/, ""), word.sub(/(ed|ing)\z/, "e"), word.sub(/(\p{L})\1(ed|ing)\z/, '\1') ]
      .any? { |form| @words.include?(form) }
  end
end

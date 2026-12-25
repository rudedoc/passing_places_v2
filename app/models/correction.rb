# Step 11's checks on a correction the model proposes for what the scanner misread: why it is
# refused, or nil. The misread text must be in the sentences, the correction keep most of its
# letters, and its words be vouched for. Where the misread text is the author's spelling, a
# word or one its book has OWN times ("Bridget", "Clanrickarde"), they are vouched for by the
# book, or by the dictionary for a word that is no name; where it is a one-off garble ("lona"),
# by the dictionary or any book ("Iona"). Generated text is never evidence: the book is.
class Correction
  OWN = 3 # times in its book: a misreading so often is the author's spelling

  # The most letters a correction may change: two, or a third; half of a misreading that is no word.
  def self.most_changed(misread, word: true) = [ 2, (misread.length / (word ? 3.0 : 2.0)).ceil ].max

  # The text as whole words: no letter or digit on either side.
  def self.pattern(text, ignore_case: false) = Regexp.new("(?<![\\p{L}\\d])#{Regexp.escape(text)}(?![\\p{L}\\d])", ignore_case ? Regexp::IGNORECASE : 0)

  def initialize(dictionary)
    @dictionary = dictionary
    @texts = Hash.new { |texts, book_id| texts[book_id] = Book.where(id: book_id).pick(:text).to_s }
    @library = Hash.new { |library, word| library[word] = Book.where("text ~* ?", "\\m#{word}\\M").exists? }
  end

  def refusal(text, fix, book_id)
    misread, correction = fix.values_at("misread", "correction")
    return "no change" if misread == correction || correction.empty?
    return "not in the book's sentences" unless text.match?(self.class.pattern(misread))

    parts = misread.scan(/\p{L}+/)
    word = parts.any? && parts.all? { |part| part.size < 3 || @dictionary.known?(part) }
    changed = TextMatch.distance(misread, correction)
    return "changes too many letters (#{changed})" if changed > self.class.most_changed(misread, word:)

    own = word || @texts[book_id].scan(self.class.pattern(misread)).size >= OWN
    unvouched = correction.scan(/\p{L}+/).find { |part| (part.size > 2 || part.match?(/\A\p{Lu}/)) && !vouched?(part, book_id, own) }
    return unless unvouched
    return "#{unvouched} is in neither the dictionary nor any book" unless own

    name?(unvouched) ? "#{unvouched}, a name, is not in the book" : "#{unvouched} is neither in the dictionary nor in the book"
  end

  private

  def vouched?(word, book_id, own)
    return true if @texts[book_id].match?(self.class.pattern(word, ignore_case: true))
    return @dictionary.known?(word) && !name?(word) if own

    @dictionary.known?(word) || @library[word]
  end

  # Known only as a name ("Brigid"), or not known at all, and with a capital.
  def name?(word) = word.match?(/\A\p{Lu}/) && !@dictionary.common?(word)
end

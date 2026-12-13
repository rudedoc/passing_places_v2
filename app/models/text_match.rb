# Checks that words the model returned really are in the book.
module TextMatch
  module_function

  # A quote must run unbroken in the text, letter for letter and with the same
  # capitals. Only punctuation, spacing and italic marks may differ.
  def quote_in?(quote, text)
    needle = letters(quote)
    needle.length >= 10 && letters(text).include?(needle)
  end

  # Names and words for where must appear as whole words, in any capitals.
  def words_in?(phrase, *texts)
    needle = words(phrase)
    needle.present? && texts.compact.any? { |text| " #{words(text)} ".include?(" #{needle} ") }
  end

  def letters(text) = text.to_s.scan(/[\p{L}\p{N}]/).join

  def words(text) = text.to_s.downcase.gsub(/[^\p{L}\p{N}]+/, " ").strip
end

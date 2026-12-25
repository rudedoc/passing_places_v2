# Checks that words the model returned really are in the book.
module TextMatch
  module_function

  # A quote must run unbroken in the text, letter for letter. Only capitals,
  # punctuation, spacing and italic marks may differ: a model often starts its
  # quote in lowercase ("he was a street-preacher" for "He was ...").
  def quote_in?(quote, text)
    needle = letters(quote).downcase
    needle.length >= 10 && letters(text).downcase.include?(needle)
  end

  # Where in the text a quote runs, by the same rule, as a range of the text's characters.
  def quote_range(quote, text)
    needle = letters(quote).downcase
    at = text.to_s.each_char.with_index.filter_map { |char, index| index if char.match?(/[\p{L}\p{N}]/) }
    haystack = at.map { |index| text[index].downcase }.join
    start = haystack.index(needle) if needle.length >= 10 && haystack.length == at.size
    start && (at[start]..at[start + needle.length - 1])
  end

  # Names and words for where must appear as whole words, in any capitals.
  def words_in?(phrase, *texts)
    needle = words(phrase)
    needle.present? && texts.compact.any? { |text| " #{words(text)} ".include?(" #{needle} ") }
  end

  def letters(text) = text.to_s.scan(/[\p{L}\p{N}]/).join

  # Letters to change, add or take away to turn one text into the other, case aside.
  def distance(from, to)
    from, to = from.downcase, to.downcase
    row = (0..to.length).to_a
    from.each_char.with_index(1) do |char, i|
      row = to.each_char.with_index(1).each_with_object([ i ]) do |(other, j), next_row|
        next_row << [ row[j] + 1, next_row[j - 1] + 1, row[j - 1] + (char == other ? 0 : 1) ].min
      end
    end
    row.last
  end

  def words(text) = text.to_s.downcase.gsub(/[^\p{L}\p{N}]+/, " ").strip
end

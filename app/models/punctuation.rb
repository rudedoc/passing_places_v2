# Puts right the marks of a book's sentences, for the phone and the story's page (Telling):
# never its words. Scans and plain-text books mix straight and curly quotation marks, with a
# space on the wrong side or one of the pair lost; they leave in the printer's underscores
# and footnote numbers, and misread an opening bracket as a brace.
module Punctuation
  MARK = /(\s*["“”]\s*)/
  # What no book prints: a sign, a slash, or a capital or digit in the middle of a word
  # ("ParUament", "13t>0"), but not in MacMahon or the Irish na nGael; a letter alone.
  GARBLED = %r{\S*(?:[<>=+\}■»«§\\|@#~^%]|(?<!\d)/|/(?!\d)|\p{L}:\p{L}|\p{Lu}\d|\d\p{Lu}|\p{Ll}\d
               |(?<!\p{L})(?!(?:Mac|Mc|Mag|Fitz|De|Le|La|Du|Van|[bdghmnt]h?)\p{Lu})\p{Lu}?\p{Ll}+\p{Lu}\p{L}
               |(?<=[\s“”,;])[b-hj-np-wyz](?=[\s“”,;]|\z))\S*}x
  # The words of two letters a voice can say, of English, Latin, names (de, le, na)
  # and references.
  SHORT = %w[ab ad ah am an as at av be by cf co de do du en et ex ft go ha he if ii in is it iv ix la le lo ma me my na nd
             no ob of oh on op or ox pa pp pt rd re se so ss st th to tu un up us ut vi we xi ye].to_set.freeze

  module_function

  def tidy(text)
    marks = text.gsub(/''|’’|‘\s?‘/, '"').gsub(/,,+/, ",").tr("{", "(").gsub(/_|[®†‡•■]|(?<=\S)\[\d{1,3}\]|\A\[\d{1,3}\]/, "").gsub(/\s?-{2,3}\s?(?!-)/, "—")
    pair(marks).gsub(/\s+/, " ").gsub(/\s+([,.;:!?)])/, '\1').strip
  end

  # The first few pieces no voice could say.
  def garbled(text)
    short = text.scan(/(?<![\p{L}\p{N}'’.&—-])\p{Ll}{2}(?![\p{L}\p{N}'’.—-])/).reject { |word| SHORT.include?(word) }
    (text.scan(GARBLED) + short).uniq.first(3)
  end

  # Every quotation opened with “ and closed with ”. One that ran on past these sentences is
  # closed at their end, and one begun before them is opened at their start; where it is the
  # whole of them it has no marks, since whoever quotes them gives their own. Old newspapers
  # open every line of a quotation again: those marks inside it go.
  def pair(text)
    parts = text.split(MARK, -1) # words at the even places, marks at the odd
    sides = parts.each_cons(3).each_slice(2).map { |(before, mark, after), _| side(mark, before, after) }
    opened = every_line = false
    sides.each_with_index do |side, index|
      at = index * 2 + 1
      every_line ||= opened && (side == :open || (side.nil? && goes_on?(sides[index..])))
      if side == :open || (side.nil? && (!opened || every_line))
        parts[at] = opened ? " " : opening(parts[at - 1], parts[at], first: index.zero?)
        opened = true
      else
        parts[0] = "“#{parts[0]}" if !opened && index.zero?
        parts[at] = opened || index.zero? ? closing(parts[at], parts[at + 1]) : " "
        opened = every_line = false
      end
    end
    paired = "#{parts.join.strip}#{'”' if opened}"
    paired[/\A“([^“”]*)”\z/, 1] || paired
  end

  # Whether a mark opens or closes: a curly one says; a straight one, by the side its space,
  # bracket or stop is on. Nil where that does not tell.
  def side(mark, before, after)
    return mark.include?("“") ? :open : :close unless mark.include?('"')
    return :open if before.blank? && after.present?

    spaced = mark.match?(/\A\s/)
    return :close if after.blank? || after.match?(/\A[,.;:!?)]/) || (!spaced && after.match?(/\A[—-]/))

    left, right = spaced || before.match?(/[(\[—-]\z/), mark.match?(/\s\z/)
    (left ? :open : :close) unless left == right
  end

  # Inside a quotation, an odd number of marks that do not tell before the one that closes it.
  def goes_on?(sides) = sides.index(&:itself).then { |known| known&.odd? && sides[known] == :close }

  # Beside a dash a mark keeps the space it had, or had not.
  def opening(before, mark, first:)
    joined = before.empty? ? first : before.match?(/[(\[]\z/) || (before.match?(/[—-]\z/) && !mark.match?(/\A\s/))
    "#{' ' unless joined}“"
  end

  def closing(mark, after) = "”#{' ' if after.match?(/\A[^,.;:!?)\]—-]/) || (after.match?(/\A[—-]/) && mark.match?(/\s\z/))}"
end

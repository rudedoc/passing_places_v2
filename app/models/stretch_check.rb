# Step 12's checks on the sentences the model chose to have read aloud of a story: what breaks
# a rule (broken), and what only sounds wrong, to be asked of it once more (faults).
module StretchCheck
  # Opens on someone or something said before it: "He", "This news", "Such was".
  POINTING = /\A["“‘(\[]*(?:He|She|They|His|Her|Their|Him|Them|This|These|Those|Such|(?:The|the) (?:latter|former|same|said))\b/
  # Opens on what came of the sentence before it: "Their reverend leader was taken", "They next marched".
  ONWARD = /\A["“‘(\[\s]*(?:(?:And|But|Then|So)\b,?\s+)?(?:He|She|They|It|His|Her|Their|Its|Afterwards|Then|One of (?:his|her|their)|After being)\b(?! (?:also (?:states|says)|will (?:also )?recall|is (?:said|stated|recorded)))/
  # A note or a heading, not a sentence: "Bernard, Vita S. Malachiæ, chap. i.", "THE CELTIC PERIOD 61".
  CITATION = /\b(?:chap|vol|vols|pp?|lib|cap|ibid|mss?|fol|rot|pat)\b\.?\s*(?:[\divxlc]+\b|\z)/i
  # A footnote the scanner ran into a sentence, by the letter that was its mark: "It was f Transactions of the".
  FOOTNOTE = /(?<=[\p{L},;.:])\s[b-hj-np-z]\s(?=["“‘']?\p{Lu}\p{Ll})/
  SCRAP = 12 # words: a citation longer than this may be in a sentence that tells something
  LEADS_ON = /(?::|\b(?:viz|as follows)\.?)[\s—–-]*\z/ # not a comma: the scanner leaves those after a last word

  module_function

  # Why a choice cannot be used at all; nil when it can.
  def broken(telling, choice)
    first, last = choice&.values_at("first", "last")
    return "no sentences were chosen" unless first.is_a?(Integer) && last.is_a?(Integer)
    return "there are no such sentences" unless first.between?(1, last) && last <= telling.sentence_spans.size
    return "it leaves out the story's own sentences (#{telling.heart.minmax.uniq.join(' to ')})" unless first <= telling.heart.min && last >= telling.heart.max

    words = words(telling, first, last)
    "it is #{words} words long, and #{Stretch::LONGEST} is the most" if words > Stretch::LONGEST && (first..last).to_a != telling.heart
  end

  # What to ask of again: the break, or how it opens, ends and runs.
  def faults(telling, choice)
    broken = broken(telling, choice)
    return [ broken ] if broken

    first, last = choice.values_at("first", "last")
    text = ->(number) { telling.numbered[number - 1].last }
    [ ("it opens with “#{text.(first).split.first(4).join(' ')}”: start at the sentence that says who or what is meant, if the passage has it" if pointing?(telling, first) && first > 1),
      ("it opens on a scrap or a note (“#{text.(first).truncate(60)}”)" if first < telling.heart.min && scrap?(text.(first))),
      ("it ends on a sentence that leads on to something else (“…#{text.(last).last(40)}”)" if last > telling.heart.max && (text.(last).match?(LEADS_ON) || scrap?(text.(last)))),
      *((first..last).to_a - telling.heart).select { |number| text.(number).match?(FOOTNOTE) }.first(2).map { |number| "it runs through a sentence broken by a footnote, sentence #{number}: start after it or stop before it" },
      *(first + 1...last).select { |number| telling.heart.exclude?(number) && scrap?(text.(number)) }.first(2).map { |number| "it runs through a heading or a note, sentence #{number} (“#{text.(number).truncate(60)}”)" } ].compact
  end

  # The choice without a scrap, or a sentence that leads nowhere, at either end of it.
  def trimmed(telling, choice)
    return choice if broken(telling, choice)

    first, last = choice.values_at("first", "last")
    first += 1 while first < telling.heart.min && scrap?(telling.numbered[first - 1].last)
    last -= 1 while last > telling.heart.max && telling.numbered[last - 1].last.then { |text| scrap?(text) || text.match?(LEADS_ON) }
    choice.merge("first" => first, "last" => last)
  end

  # The choice carried on into the next story of the passage, where that opens on what came of
  # this one. The model stopped short of it, asked twice (stretch-v2: 2 of 87 went on).
  def onward(telling, choice)
    return choice if broken(telling, choice)

    hearts = telling.story.extraction.stories.reject { |story| story.id == telling.story.id }.filter_map { |story| Telling.new(story, mended: false, whole: false).heart }
    first, last = choice.values_at("first", "last")
    while (heart = hearts.find { |numbers| numbers.min == last + 1 }) && telling.numbered[last].last.match?(ONWARD) && words(telling, first, heart.max) <= Stretch::LONGEST
      last = heart.max
    end
    choice.merge("last" => last)
  end

  def words(telling, first, last) = telling.numbered[(first - 1)..(last - 1)].sum { |_, text| text.split.size }
  def pointing?(telling, number) = telling.numbered[number - 1].last.match?(POINTING)

  def scrap?(text)
    letters = text.scan(/\p{L}/)
    letters.size < 4 || (letters.size > 5 && letters.count { |letter| letter.match?(/\p{Lu}/) } > letters.size * 0.8) || (text.split.size <= SCRAP && text.match?(CITATION))
  end
end

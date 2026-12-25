# Step 11: correct what the scanner misread in the book's sentences the phone would say of a
# story ("tlie" for "the", "Difjnus" for "Dignus"), never what the author wrote. The model
# names each misreading and what the page said, and of each word the dictionary does not know
# whether it is the author's; Ruby makes only the corrections it can check (refusal), so the
# phone still says the book's own words. A story too long to say is skipped. The checks can
# run again on the model's answers without it (recheck).
class MendStories
  VERSION = "mend-v5"
  BATCH = 20
  OWN = 3 # times in its book: a misreading so often is the author's spelling
  HEAVY = 10 # words not in the dictionary: a passage listing so many is read alone (it can make the model think without end)

  STRING = { type: "string" }.freeze
  FIX = { type: "object", additionalProperties: false, required: %w[misread correction], properties: { misread: STRING, correction: STRING } }.freeze
  PASSAGE = { type: "object", additionalProperties: false, required: %w[id fixes kept],
              properties: { id: STRING, fixes: { type: "array", items: FIX }, kept: { type: "array", items: STRING } } }.freeze
  SCHEMA = { type: "object", additionalProperties: false, required: %w[passages], properties: { passages: { type: "array", items: PASSAGE } } }.freeze

  SYSTEM = <<~TEXT.freeze
    You proofread short passages from old Irish books that a scanner read into text. Read every
    word, and list each one the scanner misread with what the printed page said:
    - letters misread, in short words as often as long ones ("tlie" for "the", "aud" for "and",
      "whicli" for "which", "Difjnus" for "Dignus");
    - names misread ("Clonmaenoise" for "Clonmacnoise", "Dnblin" for "Dublin", "Bev." for "Rev.");
    - numbers misread or broken ("llth" for "11th", "I5th" for "15th", "17 98" for "1798");
    - a word broken or run together ("vhichtime" for "which time", "distain-f" for "distance");
    - a stray letter or mark ("•the", "the.same").
    Correct the scanner, never the author: keep old spellings ("majestie", "towne"), Irish and
    Latin words, names as the author spelt them, and the author's grammar, punctuation and
    quotation marks as printed. When you cannot tell what the page said, leave the word as it is.
    Some passages list words "not in the dictionary": for each, either correct it or keep it as
    the author's; keep it only when you can tell the author wrote it so.
    Return every passage, echoing its id exactly: its fixes, each the misread text exactly as it
    stands in the passage and the correction; and the listed words you keep.
  TEXT

  def self.call(stories, client: OpenRouter.new(purpose: "mend", effort: "medium"), dictionary: Dictionary.default)
    new(stories, client:, dictionary:).call
  end

  # What the model is shown of one story: the book's sentences, and the words to vouch for.
  def self.entry(telling)
    [ "[#{telling.story.id}]", "The book's words: “#{telling.sentences}”",
      ("Not in the dictionary: #{telling.unknown.join(', ')}" if telling.unknown.any?) ].compact.join("\n")
  end

  # The most letters a correction may change: two, or a third; half of a misreading that is no word.
  def self.most_changed(misread, word: true) = [ 2, (misread.length / (word ? 3.0 : 2.0)).ceil ].max

  def self.recheck(mendings, dictionary: Dictionary.default) = new([], client: nil, dictionary:).recheck(mendings)

  def initialize(stories, client:, dictionary:)
    @stories, @client, @dictionary = stories, client, dictionary
    @texts = Hash.new { |texts, book_id| texts[book_id] = Book.where(id: book_id).pick(:text).to_s }
    @library = Hash.new { |library, word| library[word] = Book.where("text ~* ?", "\\m#{word}\\M").exists? }
  end

  def call
    done = Mending.where(story_id: @stories.map(&:id), outcome: %w[mended unchanged], mend_version: VERSION).pluck(:story_id).to_set
    sent, unsent = @stories.reject { |story| done.include?(story.id) }.map { |story| Telling.new(story, dictionary: @dictionary, mended: false) }.partition(&:fits?)
    save(unsent.map { |telling| row(telling.story, outcome: "skipped", reason: "Not read: #{telling.why_not}.") })
    light, heavy = sent.partition { |telling| telling.unknown.size < HEAVY }
    (light.each_slice(BATCH).to_a + heavy.map { |telling| [ telling ] }).each { |batch| save(mended(batch)) }
    Mending.where(story_id: @stories.map(&:id))
  end

  # The checks again, on the model's answers from an earlier reading of the same sentences.
  def recheck(mendings)
    rows = mendings.select(&:read?).filter_map do |mending|
      telling = Telling.new(mending.story, dictionary: @dictionary, mended: false)
      mend(telling, mending.slice("fixes", "kept"), mending.llm_call) if telling.sentences == mending.original
    end
    save(rows)
    Mending.where(story_id: rows.map { |row| row[:story_id] })
  end

  private

  def mended(batch)
    llm_call = @client.complete(system: SYSTEM, prompt: "PASSAGES:\n\n#{batch.map { |telling| self.class.entry(telling) }.join("\n\n")}", schema: SCHEMA)
    answers = llm_call.answer_json.fetch("passages").index_by { |answer| answer["id"].to_s.delete("[] ") }
    batch.map do |telling|
      answer = answers[telling.story.id.to_s]
      next row(telling.story, llm_call, outcome: "failed", reason: "The model gave no answer for it.", original: telling.sentences) unless answer

      mend(telling, answer, llm_call)
    end
  rescue OpenRouter::Error => error
    raise unless error.llm_call # no call was made: no key, or the budget is spent
    return batch.each_slice((batch.size / 2.0).ceil).flat_map { |half| mended(half) } if error.ran_out? && batch.size > 1 # asked again at once, in halves

    batch.map { |telling| row(telling.story, error.llm_call, outcome: "failed", reason: "The model's reading failed: #{error.message}", original: telling.sentences) }
  end

  # Makes each correction that passes the checks, longest misreading first; keeps the
  # listed words the model vouched for; and says which words are still unknown.
  def mend(telling, answer, llm_call)
    text = telling.sentences
    fixes = answer["fixes"].map { |fix| fix.slice("misread", "correction").transform_values { |value| value.to_s.strip } }.uniq
    fixes = fixes.sort_by { |fix| -fix["misread"].length }.map do |fix|
      refusal = refusal(text, fix, telling.story)
      text = text.gsub(pattern(fix["misread"]), fix["correction"]) unless refusal
      fix.merge("outcome" => refusal ? "refused" : "made", "reason" => refusal)
    end
    # A word of three letters is not kept as the author's: those kept were fragments ("yth", "uue").
    listed = telling.unknown.reject { |word| word.size <= 3 }.index_by(&:downcase)
    kept = answer["kept"].filter_map { |word| listed[word.to_s.strip.downcase] }.uniq
    # A correction's own words were checked against the dictionary or the book ("knowinge").
    vouched = kept + fixes.select { |fix| fix["outcome"] == "made" }.flat_map { |fix| fix["correction"].scan(/\p{L}+/) }
    unknown = Telling.unknown(text, @dictionary).reject { |word| vouched.any? { |keep| keep.casecmp?(word) } }
    made = fixes.count { |fix| fix["outcome"] == "made" }
    row(telling.story, llm_call, outcome: made.positive? ? "mended" : "unchanged", original: telling.sentences, text:, fixes:, kept:, unknown:,
                                 reason: reason(made, fixes.size - made, kept, unknown))
  end

  # Why a correction is not made, or nil: the misread text must be in the sentences, the
  # correction keep most of its letters, and its words be vouched for.
  def refusal(text, fix, story)
    misread, correction = fix.values_at("misread", "correction")
    return "no change" if misread == correction || correction.empty?
    return "not in the book's sentences" unless text.match?(pattern(misread))

    parts = misread.scan(/\p{L}+/)
    word = parts.any? && parts.all? { |part| part.size < 3 || @dictionary.known?(part) }
    changed = TextMatch.distance(misread, correction)
    return "changes too many letters (#{changed})" if changed > self.class.most_changed(misread, word:)

    own = word || @texts[story.book_id].scan(pattern(misread)).size >= OWN
    unvouched = correction.scan(/\p{L}+/).find { |part| (part.size > 2 || part.match?(/\A\p{Lu}/)) && !vouched?(part, story.book_id, own) }
    return unless unvouched
    return "#{unvouched} is in neither the dictionary nor any book" unless own

    name?(unvouched) ? "#{unvouched}, a name, is not in the book" : "#{unvouched} is neither in the dictionary nor in the book"
  end

  # A word of a correction is vouched for by its book. Where the misread text is the author's
  # spelling, a word or one its book has OWN times ("Bridget", "Clanrickarde"), else only by the
  # dictionary, and not for a name; where it is a one-off garble ("lona"), by the dictionary or
  # any book ("Iona").
  def vouched?(word, book_id, own)
    return true if @texts[book_id].match?(/(?<![\p{L}\d])#{Regexp.escape(word)}(?![\p{L}\d])/i)
    return @dictionary.known?(word) && !name?(word) if own

    @dictionary.known?(word) || @library[word]
  end

  # Known only as a name ("Brigid"), or not known at all, and with a capital.
  def name?(word) = word.match?(/\A\p{Lu}/) && !@dictionary.common?(word)

  def pattern(misread) = /(?<![\p{L}\d])#{Regexp.escape(misread)}(?![\p{L}\d])/

  def reason(made, refused, kept, unknown)
    [ (made.zero? ? "No correction made" : "#{made} #{"correction".pluralize(made)} made") + (refused.positive? ? ", #{refused} refused." : "."),
      ("Kept as the author's: #{kept.join(', ')}." if kept.any?),
      ("Still unknown: #{unknown.first(5).join(', ')}." if unknown.any?) ].compact.join(" ")
  end

  def row(story, llm_call = nil, outcome:, reason:, original: nil, text: nil, fixes: [], kept: [], unknown: [])
    { story_id: story.id, llm_call_id: llm_call&.id, outcome:, original:, text:, fixes:, kept:, unknown:, reason:, mend_version: VERSION }
  end

  def save(rows)
    return if rows.empty?

    Mending.transaction do
      Mending.where(story_id: rows.map { |row| row[:story_id] }).delete_all
      Mending.insert_all!(rows)
    end
  end
end

# Step 4 of 8. Asks the model for the stories in one passage, each with what
# happened, a quote and the book's own words for where it happens. The words are
# then checked against the book, and each story keeps the result: a model can
# tidy a quote or supply a place name from its own knowledge, and neither is
# evidence. Other names for the place are kept only if the book has them.
# A passage already read is not read again, so a stopped run resumes without
# paying twice. After a change to the checks alone, recheck applies them to the
# saved answers without asking the model again.
class ExtractStories
  VERSION = "extract-v3"

  PLACE_TYPES = [
    "town or village", "townland", "parish", "barony", "county", "castle", "church or abbey",
    "house or demesne", "holy well", "ancient monument", "lake", "river", "mountain or hill",
    "island", "coast or bay", "valley or pass", "street or building", "other"
  ].freeze

  NULLABLE_STRING = { type: [ "string", "null" ] }.freeze
  SCHEMA = {
    type: "object", additionalProperties: false, required: [ "stories" ],
    properties: {
      stories: {
        type: "array",
        items: {
          type: "object", additionalProperties: false,
          required: %w[title happened summary quote place_name other_names place_words place_type within],
          properties: {
            title: { type: "string" }, happened: { type: "string" }, summary: { type: "string" }, quote: { type: "string" },
            place_name: NULLABLE_STRING, other_names: { type: "array", items: { type: "string" } }, place_words: NULLABLE_STRING,
            place_type: { type: "string", enum: PLACE_TYPES }, within: NULLABLE_STRING
          }
        }
      }
    }
  }.freeze

  SYSTEM = <<~PROMPT.freeze
    You read one passage from a book about Ireland and list the stories in it that happen at a place.

    A story is something that happened, or is told as having happened, at a place: an event, a legend,
    a battle, a crime, a haunting, a miracle, or a gathering held there, such as a fair or a pattern.
    For each story you must be able to say what happened: who did what, at the place. If you cannot,
    it is not a story. These are not stories: scenery or ruins described; who owned, leased or lived in
    a place; the terms of a lease, grant or will; an inscription or monument described; the history of
    a family or a district summed up; verses that only mention a place; directions; notices of hotels or
    shops; a tale the passage says is told elsewhere in the book. Many passages hold no story; then
    return an empty list.

    For each story give:
    - title: a short title, in your words.
    - happened: one clause, in your words, saying who did what at the place, such as "a press-gang
      seized twenty-seven haymakers waiting for a ship".
    - summary: one sentence, in your words.
    - quote: 15 to 40 words copied exactly from the passage, character for character, that tell the
      heart of the story. Do not tidy spelling or punctuation, and do not join sentences with an ellipsis.
    - place_name: the name of the place where the event happened, not where someone in the story lived,
      came from or was buried, unless that is the event. Give the most specific name the passage gives,
      as a map or gazetteer would list it: leave out a leading "the", and a last word that only says
      what the place is or what was held there (lands, fair, barrack, churchyard, demesne) when the
      rest is a name on its own: "the lands of Cruiserath" gives "Cruiserath", "Donnybrook Fair" gives
      "Donnybrook". Keep words that belong to the name: "Dublin Castle", "Lucan Road", "St. Patrick's
      Island". Spell it exactly as the passage or its chapter heading spells it. null if neither names
      the place. Never supply a name from your own knowledge.
    - other_names: any other names the passage itself gives the same place, spelled as it spells them,
      such as the second name in "Monkstown or Carrickbrennan" or "Fercualann, now Powerscourt". An
      empty list if there are none.
    - place_words: the passage's own words that say where it happens, copied exactly, with any finer
      spot it gives, such as "at the wall of Woodlands demesne". null if there are none.
    - place_type: what kind of place place_name is, only as the passage itself calls it (a castle,
      a church, a village); "other" if the passage does not say. Never from your own knowledge.
    - within: a larger place (town, parish, barony or county) that the passage, its chapter heading
      or the book's title puts the story in, spelled as the book spells it. null if none is given.
  PROMPT

  class Error < StandardError; end

  # Room for long reasoning: 2 of 178 passages ran past 16,000 tokens (14 December).
  def self.call(passage, client: OpenRouter.new(purpose: "extract", max_tokens: 32_000)) = new(passage, client).call

  def self.recheck(extraction) = new(extraction.passage, nil).recheck(extraction)

  def initialize(passage, client)
    @passage = passage
    @book = passage.book
    @client = client
  end

  def call
    return @passage.extraction if @passage.extraction&.read?

    Extraction.where(passage: @passage).delete_all
    llm_call = @client.complete(system: SYSTEM, prompt:, schema: SCHEMA, subject: @passage)
    save(llm_call, llm_call.answer_json.fetch("stories"))
  rescue OpenRouter::Error => error
    raise unless error.llm_call # no call was made: no key, or the budget is spent

    Extraction.create!(passage: @passage, llm_call: error.llm_call, status: "failed", error: error.message, extract_version: VERSION)
  end

  # Checks the stories of a read passage again, keeping them (and their ids). The
  # model's answer stands only if it was given to today's prompt and format.
  def recheck(extraction)
    request = extraction.llm_call.request
    asked = [ request.dig("messages", 0, "content"), request.dig("messages", 1, "content"), request.dig("response_format", "json_schema", "schema") ]
    unless asked == [ SYSTEM, prompt, SCHEMA.deep_stringify_keys ]
      raise Error, "#{@passage.label} was read with another prompt or format: read it again to use #{VERSION}"
    end

    Extraction.transaction do
      extraction.stories.each { |story| story.update!(checked(story.attributes.symbolize_keys)) }
      extraction.update!(extract_version: VERSION)
    end
    extraction
  end

  def prompt
    <<~PROMPT
      Book: #{@book.title}#{" by #{@book.author}" if @book.author}#{" (#{@book.published_year})" if @book.published_year}
      Chapter: #{@passage.chapter || "none"}

      Passage:
      <<<
      #{@passage.text}
      >>>
    PROMPT
  end

  private

  def save(llm_call, stories)
    Extraction.transaction do
      extraction = Extraction.create!(passage: @passage, llm_call:, status: "read", extract_version: VERSION)
      stories.each.with_index(1) do |story, position|
        extraction.stories.create!(book: @book, position:, **checked(story.symbolize_keys))
      end
      extraction
    end
  end

  def checked(story)
    text, chapter, title = @passage.text, @passage.chapter, @book.title
    story.slice(:title, :happened, :summary, :quote, :place_name, :place_words, :place_type, :within).merge(
      other_names: Array(story[:other_names]).select { |name| TextMatch.words_in?(name, text, chapter) }.uniq,
      quote_found: TextMatch.quote_in?(story[:quote], text),
      place_name_found: TextMatch.words_in?(story[:place_name], text, chapter),
      place_words_found: TextMatch.words_in?(story[:place_words], text),
      within_found: TextMatch.words_in?(story[:within], text, chapter, title)
    )
  end
end

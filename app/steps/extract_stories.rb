# Step 4 of 7. Asks the model for the stories in one passage, each with a quote
# and the book's own words for where it happens. The words are then checked
# against the book, and each story keeps the result: a model can tidy a quote
# or supply a place name from its own knowledge, and neither is evidence.
# A passage already read is not read again, so a stopped run resumes without
# paying twice. After a change to the checks alone, recheck applies them to the
# saved answers without asking the model again.
class ExtractStories
  VERSION = "extract-v2"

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
          required: %w[title summary quote place_name place_words place_type within],
          properties: {
            title: { type: "string" }, summary: { type: "string" }, quote: { type: "string" },
            place_name: NULLABLE_STRING, place_words: NULLABLE_STRING,
            place_type: { type: "string", enum: PLACE_TYPES }, within: NULLABLE_STRING
          }
        }
      }
    }
  }.freeze

  SYSTEM = <<~PROMPT.freeze
    You read one passage from a book about Ireland and list the stories in it that happen at a place.

    A story is something that happened, or is told as having happened, at a place: an event, a legend,
    a custom kept there, a battle, a crime, a haunting, a miracle, a piece of local history. Scenery,
    directions, notices of hotels or shops, and mentions of a tale told elsewhere in the book are not
    stories. Many passages hold no story; then return an empty list.

    For each story give:
    - title: a short title, in your words.
    - summary: one sentence, in your words.
    - quote: 15 to 40 words copied exactly from the passage, character for character, that tell the
      heart of the story. Do not tidy spelling or punctuation, and do not join sentences with an ellipsis.
    - place_name: the most specific name of where the story happens, spelled exactly as the passage or
      its chapter heading spells it. null if neither names the place. Never supply a name from your own
      knowledge.
    - place_words: the passage's own words that say where it happens, copied exactly, such as
      "near the gate leading to Athboy". null if there are none.
    - place_type: what kind of place place_name is, as the passage describes it; "other" if unclear.
    - within: a larger place (town, parish, barony or county) that the passage, its chapter heading
      or the book's title puts the story in, spelled as the book spells it. null if none is given.
  PROMPT

  class Error < StandardError; end

  def self.call(passage, client: OpenRouter.new(purpose: "extract")) = new(passage, client).call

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
    story.slice(:title, :summary, :quote, :place_name, :place_words, :place_type, :within).merge(
      quote_found: TextMatch.quote_in?(story[:quote], text),
      place_name_found: TextMatch.words_in?(story[:place_name], text, chapter),
      place_words_found: TextMatch.words_in?(story[:place_words], text),
      within_found: TextMatch.words_in?(story[:within], text, chapter, title)
    )
  end
end

ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)

    # Tests never call the model, Logainm, Wikidata, the Internet Archive or the heritage services: these stand in for them.
    class FakeModel
      def initialize(*answers) = @answers = answers

      def complete(system:, prompt:, schema:, subject: nil)
        answer = @answers.shift
        raise answer if answer.is_a?(Exception)

        request = { messages: [ { role: "system", content: system }, { role: "user", content: prompt } ],
                    response_format: { type: "json_schema", json_schema: { name: "response", strict: true, schema: } } }
        LlmCall.create!(purpose: "extract", model: "fake", subject:, request:,
                        response: { "choices" => [ { "message" => { "content" => answer.to_json } } ] })
      end
    end

    class FakeLogainm
      attr_reader :asked

      def initialize(answers) = (@answers = answers) && (@asked = [])

      def search(query)
        @asked << query
        results = @answers.fetch(query, [])
        { "totalCount" => results.size, "results" => results }
      end

      def place(id) = @answers.fetch(id.to_i) { raise Logainm::Error, "Logainm GET /#{id} → 404" }
    end

    # The National Monuments Service's feature services: records by service name, and by layer for World Heritage.
    class FakeHeritageData
      def initialize(records) = @records = records

      def records(service, layer: 0) = @records.fetch(service == "UNESCOHeritageSites" ? "#{service}/#{layer}" : service, [])
    end

    class FakeWikidata
      attr_reader :asked

      def initialize(answers) = (@answers = answers) && (@asked = [])

      def entries_for(logainm_id)
        @asked << logainm_id
        answer = @answers.fetch(logainm_id, [])
        answer.is_a?(Exception) ? raise(answer) : answer
      end
    end

    # The Internet Archive: hits for each search whose query includes a key, and item records by identifier.
    class FakeArchive
      attr_reader :asked, :checked

      def initialize(hits = {}, items = {}) = (@hits, @items, @asked, @checked = hits, items, [], [])

      def search(query)
        @asked << query
        @hits.select { |key, _| query.include?(key) }.values.flatten.map(&:dup)
      end

      def item(identifier)
        @checked << identifier
        answer = @items[identifier]
        answer.is_a?(Exception) ? raise(answer) : answer
      end
    end

    class FakeGutenberg
      def initialize(records = []) = @records = records

      attr_reader :records
    end

    # A search hit, as InternetArchive#search gives it.
    def archive_hit(identifier, title, **values)
      { identifier:, title:, author: nil, year: 1850, volume: nil, subjects: [], downloads: 10, **values }
    end

    # One row of a Wikidata answer, for an entry giving a Logainm id.
    def wikidata_row(item, label, links: 3, **values)
      { "item" => "http://www.wikidata.org/entity/#{item}", "itemLabel" => label, "links" => links.to_s, **values.transform_keys(&:to_s) }
    end

    def create_book(text: "First paragraph.", counties: [], **attributes)
      Book.create!(provider: "gutenberg", provider_id: SecureRandom.hex(4), slug: "book-#{SecureRandom.hex(4)}", title: "A Book",
                   rights_status: "public_release", counties:, original_text: text, original_sha256: "x" * 64, text:, **attributes)
    end

    def create_passage(book: create_book, text: "Long ago at Muckross the friars kept a yew tree that no one dared to cut.", chapter: "MUCKROSS")
      Passage.create!(book:, position: book.passages.count + 1, chapter:, kind: "prose", text:, start_offset: 0, end_offset: text.length, split_version: "test")
    end

    def create_story(passage: create_passage, **attributes)
      extraction = passage.extraction || Extraction.create!(passage:, status: "read", extract_version: "test")
      extraction.stories.create!(book: passage.book, position: extraction.stories.count + 1, title: "A tale", quote: "x" * 12,
                                 quote_found: true, place_type: "other", **attributes)
    end

    # Rated by step 10, which lets a story on the map from "worth a mention" (3) up.
    def rate(story, band = 3)
      rating = Rating.find_or_initialize_by(story:)
      rating.update!(band:, outcome: band ? "rated" : "skipped", reason: "x", rate_version: "test")
      story
    end

    # A Logainm place hash, shaped as the API answers it.
    def logainm(id, name, category: "townland", county: "Kerry", within: [], lat: 52.0, lng: -9.5, accurate: true)
      containers = [ { "nameEN" => county, "category" => { "id" => "CON", "nameEN" => "county" } } ] +
                   within.map { |container| { "nameEN" => container, "category" => { "id" => "PAR", "nameEN" => "civil parish" } } }
      { "id" => id, "placenames" => [ { "language" => "en", "main" => true, "wording" => name } ],
        "categories" => [ { "nameEN" => category } ], "includedIn" => containers,
        "geography" => { "accurate" => accurate, "coordinates" => [ { "latitude" => lat, "longitude" => lng } ] } }
    end

    def lookup_with(story, *places)
      places.each { |data| Place.record!(data) }
      Lookup.create!(story:, status: "found", queries: [], logainm_ids: places.map { |data| data["id"] }, lookup_version: "test")
    end
  end
end

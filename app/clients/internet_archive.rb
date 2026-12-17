require "net/http"

# The Internet Archive (archive.org): its catalogue search and each item's
# record. Read only by FindBooks, and never a book's text.
class InternetArchive
  SEARCH = "https://archive.org/advancedsearch.php"
  AGENT = "passing-places/0.1 (Irish books read into stories, placed with Logainm)"
  FIELDS = %w[identifier title creator year volume subject downloads].freeze
  ROWS = 500
  MOST = 5_000
  TEXT_FORMATS = %w[DjVuTXT Text].freeze

  class Error < StandardError; end

  def initialize(pause: 0.25) = @pause = pause

  # A query's hits, most downloaded first, at most MOST of them.
  def search(query)
    hits = []
    (1..).each do |page|
      params = { q: query, rows: ROWS, page:, output: "json", "sort[]" => "downloads desc" }
      found = get("#{SEARCH}?#{URI.encode_www_form(params)}#{FIELDS.map { |field| "&fl[]=#{field}" }.join}")["response"]
      hits.concat(found["docs"].map { |doc| hit(doc) })
      break if found["docs"].empty? || hits.size >= [ found["numFound"].to_i, MOST ].min
    end
    hits.first(MOST)
  end

  # An item's record: its text file (the OCR's _djvu.txt first) and whether it
  # is a lending copy, whose text cannot be downloaded. Nil if there is no item.
  def item(identifier)
    data = get("https://archive.org/metadata/#{identifier}")
    return if data.blank? || data["metadata"].blank?

    text = Array(data["files"]).select { |file| TEXT_FORMATS.include?(file["format"]) }
                               .min_by { |file| [ file["name"].end_with?("_djvu.txt") ? 0 : 1, -file["size"].to_i ] }
    { restricted: data.dig("metadata", "access-restricted-item").to_s == "true",
      text_url: text && "https://archive.org/download/#{identifier}/#{text['name'].split('/').map { |part| ERB::Util.url_encode(part) }.join('/')}",
      text_bytes: text && text["size"].to_i }
  end

  private

  def hit(doc)
    first = ->(key) { Array(doc[key]).first&.to_s&.strip.presence }
    { identifier: doc["identifier"], title: first["title"] || doc["identifier"], author: first["creator"],
      year: Integer(first["year"].to_s[0, 4], exception: false), volume: first["volume"],
      subjects: Array(doc["subject"]).map(&:to_s), downloads: doc["downloads"].to_i }
  end

  def get(url)
    uri = URI(url)
    request = Net::HTTP::Get.new(uri, "User-Agent" => AGENT)
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 90) { |http| http.request(request) }
    raise Error, "archive.org #{uri.path} → #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    sleep @pause
    JSON.parse(response.body)
  rescue SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError, JSON::ParserError => error
    raise Error, "archive.org #{uri&.path} failed: #{error.message}"
  end
end

require "net/http"

# The Logainm API (logainm.ie, run by Gaois), which answers JSON to a key in
# X-Api-Key. Read through PlaceSearch, which keeps every answer.
class Logainm
  BASE = "https://www.logainm.ie/api/v1.1"

  class Error < StandardError; end

  def place(id) = get("#{BASE}/#{id}")

  # Every place answering to a name, across all pages.
  def search(query)
    first = get(BASE, Query: query)
    pages = (2..first["totalPages"].to_i).map { |page| get(BASE, Query: query, Page: page) }
    { "totalCount" => first["totalCount"].to_i, "results" => [ first, *pages ].flat_map { |page| Array(page["results"]) } }
  end

  private

  def get(url, params = {})
    uri = URI(url)
    uri.query = URI.encode_www_form(params) if params.any?
    request = Net::HTTP::Get.new(uri)
    request["X-Api-Key"] = api_key
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 30) { |http| http.request(request) }
    raise Error, "Logainm GET #{uri.path} → #{response.code}: #{response.body.to_s[0, 200]}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  end

  def api_key
    ENV["GAOIS_API_KEY"].presence || Rails.application.credentials.dig(:gaois, :api_key) or
      raise Error, "no Gaois API key: set GAOIS_API_KEY or credentials gaois.api_key"
  end
end

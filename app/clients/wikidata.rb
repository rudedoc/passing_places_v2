require "net/http"

# Wikidata's query service (query.wikidata.org), asked in SPARQL. Read only by
# DescribePlace, and only by Logainm id (Wikidata's property P5097), never by name.
class Wikidata
  ENDPOINT = URI("https://query.wikidata.org/sparql")
  AGENT = "passing-places/0.1 (Irish books read into stories, placed with Logainm)"

  class Error < StandardError; end

  # Every entry giving this Logainm id: one row for each mix of its values.
  def entries_for(logainm_id)
    query(<<~SPARQL)
      SELECT ?item ?itemLabel ?itemDescription ?ga ?links ?article ?image ?inception ?kindLabel WHERE {
        ?item wdt:P5097 "#{Integer(logainm_id)}" ; wikibase:sitelinks ?links .
        OPTIONAL { ?item rdfs:label ?ga FILTER(LANG(?ga) = "ga") }
        OPTIONAL { ?article schema:about ?item ; schema:isPartOf <https://en.wikipedia.org/> }
        OPTIONAL { ?item wdt:P18 ?image }
        OPTIONAL { ?item wdt:P571 ?inception }
        OPTIONAL { ?item wdt:P31 ?kind }
        SERVICE wikibase:label { bd:serviceParam wikibase:language "en". }
      }
    SPARQL
  end

  private

  def query(sparql)
    request = Net::HTTP::Post.new(ENDPOINT, "Accept" => "application/sparql-results+json", "User-Agent" => AGENT)
    request.set_form_data("query" => sparql)
    response = Net::HTTP.start(ENDPOINT.host, ENDPOINT.port, use_ssl: true, open_timeout: 10, read_timeout: 60) { |http| http.request(request) }
    raise Error, "Wikidata query → #{response.code}: #{response.body.to_s[0, 200]}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body).dig("results", "bindings").map { |row| row.transform_values { |cell| cell["value"] } }
  rescue SocketError, Timeout::Error, SystemCallError, JSON::ParserError => error
    raise Error, "Wikidata query failed: #{error.message}"
  end
end

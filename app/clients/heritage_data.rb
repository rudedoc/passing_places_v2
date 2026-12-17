require "net/http"

# The National Monuments Service's feature services on ArcGIS Online, the datasets
# archaeology.ie links to. Read only by LoadMonuments.
class HeritageData
  ROOT = "https://services-eu1.arcgis.com/HyjXgkV6KGMSF3jt/arcgis/rest/services".freeze
  PAGE = 2_000

  class Error < StandardError; end

  # Every record of a layer: its fields, with "latitude" and "longitude" from its geometry
  # (a point, or the middle of a boundary's extent).
  def records(service, layer: 0)
    records = []
    loop do
      page = query(service, layer, records.size)
      records.concat(page["features"].map { |feature| feature["attributes"].merge(centre(feature["geometry"])) })
      return records unless page["exceededTransferLimit"] && page["features"].any?
    end
  end

  private

  def query(service, layer, offset)
    uri = URI("#{ROOT}/#{service}/FeatureServer/#{layer}/query")
    uri.query = URI.encode_www_form(where: "1=1", outFields: "*", returnGeometry: true, outSR: 4326, resultOffset: offset, resultRecordCount: PAGE, f: "json")
    response = Net::HTTP.get_response(uri)
    body = JSON.parse(response.body)
    raise Error, "#{service} → #{response.code} #{body['error']}" if !response.is_a?(Net::HTTPSuccess) || body["error"]

    body
  rescue SocketError, Timeout::Error, SystemCallError, JSON::ParserError => error
    raise Error, "#{service} failed: #{error.message}"
  end

  def centre(geometry)
    return {} unless geometry

    xs, ys = geometry.key?("x") ? [ [ geometry["x"] ], [ geometry["y"] ] ] : geometry["rings"].flatten(1).transpose
    { "latitude" => (ys.minmax.sum / 2.0).round(6), "longitude" => (xs.minmax.sum / 2.0).round(6) }
  end
end

# Loads Ireland's OpenStreetMap landmarks (© OpenStreetMap contributors, ODbL) into
# osm_features, replacing what was there, from a Geofabrik extract (.osm.pbf). osm2pgsql
# reads it through config/osm_features.lua into a schema of its own in this database,
# osm_import; the rows are copied into osm_features and the schema dropped. Run from a rake
# task, in the foreground: under a minute.
class LoadOsm
  STYLE = Rails.root.join("config/osm_features.lua").to_s
  SCHEMA = "osm_import".freeze
  COLUMNS = "osm_type, osm_id, kind, name, name_ga, latitude, longitude, tags".freeze
  STAGED = <<~SQL.squish.freeze
    SELECT CASE osm_type WHEN 'N' THEN 'node' WHEN 'W' THEN 'way' ELSE 'relation' END, osm_id, kind, name, name_ga,
           round(ST_Y(geom)::numeric, 6), round(ST_X(geom)::numeric, 6), tags FROM #{SCHEMA}.features
  SQL

  class Error < StandardError; end

  def self.call(...) = new(...).call

  def initialize(pbf)
    @pbf = pbf
  end

  # The number of features loaded of each kind.
  def call
    raise Error, "No extract at #{@pbf}" unless File.exist?(@pbf)

    connection.execute("DROP SCHEMA IF EXISTS #{SCHEMA} CASCADE; CREATE SCHEMA #{SCHEMA}")
    system("osm2pgsql", "--log-progress=false", "--schema=#{SCHEMA}", *database, "-O", "flex", "-S", STYLE, @pbf, exception: true)
    OsmFeature.transaction do
      OsmFeature.delete_all
      connection.execute("INSERT INTO osm_features (#{COLUMNS}) #{STAGED}")
    end
    OsmFeature.group(:kind).count
  ensure
    connection.execute("DROP SCHEMA IF EXISTS #{SCHEMA} CASCADE")
  end

  private

  def connection = OsmFeature.connection

  # osm2pgsql's flags for this app's database.
  def database
    config = OsmFeature.connection_db_config.configuration_hash
    { "-d" => config[:database], "-H" => config[:host], "-P" => config[:port], "-U" => config[:username] }.compact.flatten.map(&:to_s)
  end
end

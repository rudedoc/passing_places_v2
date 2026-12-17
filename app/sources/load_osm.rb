# Loads Ireland's OpenStreetMap landmarks (© OpenStreetMap contributors, ODbL) into
# osm_features, replacing what was there, from a Geofabrik extract (.osm.pbf). osm2pgsql
# reads it through config/osm_features.lua into a schema of its own in this database,
# osm_import; the rows are copied into osm_features, each with the county whose boundary
# holds it, and the schema dropped. Run from a rake task, in the foreground: about a minute.
class LoadOsm
  STYLE = Rails.root.join("config/osm_features.lua").to_s
  SCHEMA = "osm_import".freeze
  COLUMNS = "osm_type, osm_id, kind, name, name_ga, latitude, longitude, tags, county".freeze
  # The counties cut into small pieces, so that finding the one holding each point is quick.
  PIECES = <<~SQL.squish.freeze
    CREATE TABLE #{SCHEMA}.county_pieces AS SELECT name, ST_Subdivide(geom, 256) AS geom FROM #{SCHEMA}.counties;
    CREATE INDEX ON #{SCHEMA}.county_pieces USING gist (geom)
  SQL
  STAGED = <<~SQL.squish.freeze
    SELECT CASE osm_type WHEN 'N' THEN 'node' WHEN 'W' THEN 'way' ELSE 'relation' END, osm_id, kind, f.name, name_ga,
           round(ST_Y(f.geom)::numeric, 6), round(ST_X(f.geom)::numeric, 6), tags,
           (SELECT p.name FROM #{SCHEMA}.county_pieces p WHERE ST_Intersects(p.geom, f.geom) LIMIT 1)
    FROM #{SCHEMA}.features f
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
    connection.execute(PIECES)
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

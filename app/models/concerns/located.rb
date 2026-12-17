# A row with a latitude and longitude, found by distance on the earth's surface (PostGIS).
# POINT is the expression each table's spatial index is built on (see EnablePostgis), so
# searches on it use the index.
module Located
  extend ActiveSupport::Concern

  POINT = "geography(ST_SetSRID(ST_MakePoint(longitude::float8, latitude::float8), 4326))".freeze

  included do
    scope :located, -> { where.not(latitude: nil) }
  end

  class_methods do
    # Those within this many metres of a point, nearest first, each with its distance in metres.
    def near(latitude, longitude, metres)
      here = format("geography(ST_SetSRID(ST_MakePoint(%.7f, %.7f), 4326))", longitude.to_f, latitude.to_f)
      where("ST_DWithin(#{POINT}, #{here}, ?)", metres.to_f)
        .select("#{table_name}.*", "round(ST_Distance(#{POINT}, #{here})) AS metres").order("metres")
    end
  end
end

# Points ({ "latitude", "longitude" }) grouped into sites, and the distance between them.
module Sites
  module_function

  # Grouped, nearest first, each within this many metres of its site's first point.
  def around_first(points, metres)
    points.sort_by { |point| point["metres"].to_i }.each_with_object([]) do |point, sites|
      site = sites.find { |members| apart(members.first, point) <= metres }
      site ? site << point : sites << [ point ]
    end
  end

  # Grouped in chains, each within this many metres of another of its site: a street's stretches are one site.
  def chained(points, metres)
    points.each_with_object([]) do |point, sites|
      joined = sites.select { |site| site.any? { |member| apart(member, point) <= metres } }
      sites.replace(sites - joined + [ [ *joined.flatten(1), point ] ])
    end
  end

  # Metres between two points, on a flat earth: good to a metre over a few kilometres.
  def apart(one, other)
    north = one["latitude"] - other["latitude"]
    east = (one["longitude"] - other["longitude"]) * Math.cos(one["latitude"] * Math::PI / 180)
    Math.sqrt(north**2 + east**2) * 111_320
  end
end

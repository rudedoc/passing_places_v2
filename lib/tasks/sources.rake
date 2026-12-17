# The sources loaded from outside the books, to find the landmark a story names inside its
# place. Neither calls the model; each replaces its table.
namespace :sources do
  desc "Load the National Monuments Service's records into monuments (SMR=, WRECKS= the two CSVs; the lists are fetched)"
  task monuments: :environment do
    counts = LoadMonuments.call(smr: ENV.fetch("SMR", "storage/sources/smr.csv"), wrecks: ENV.fetch("WRECKS", "storage/sources/wrecks.csv"))
    puts counts.map { |source, count| "#{source} #{count}" }.join(", ")
    puts Monument.list_counts.map { |list, count| "#{list} #{count}" }.join(", ")
  end

  desc "Load Ireland's OpenStreetMap landmarks into osm_features (PBF= the Geofabrik extract; needs osm2pgsql)"
  task osm: :environment do
    counts = LoadOsm.call(ENV.fetch("PBF", "storage/sources/ireland-and-northern-ireland.osm.pbf"))
    puts "#{counts.values.sum} features: " + counts.sort_by { |_, count| -count }.first(15).map { |kind, count| "#{kind} #{count}" }.join(", ")
  end
end

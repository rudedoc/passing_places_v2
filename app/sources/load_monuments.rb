require "csv"

# Loads the National Monuments Service's open data (archaeology.ie, CC BY 4.0) into
# monuments, replacing what was there:
# - the Sites and Monuments Record (SMR), a row for each record, from its national CSV. It
#   names no monument. Five smaller datasets list SMR records: holy wells, stone circles,
#   sweathouses, rock art and Monuments to Visit. Each adds itself to its records' lists,
#   and Monuments to Visit adds a name and locality. A listed record the CSV lacks gets a
#   row of its own.
# - the Wreck Inventory of Ireland, a row for each wreck, from its CSV. Most have no position.
# - the World Heritage properties, at the middle of their boundaries.
# An SMR record with no position has ITM coordinates of 0, 0, and its latitude and longitude
# point into the Atlantic: it is kept, unlocated. Each source row is kept whole in raw.
class LoadMonuments
  LISTS = { "holy_wells" => "National_Monuments_Service_Holy_Wells", "stone_circles" => "National_Monuments_Service_Stone_Circles",
            "sweathouses" => "NMS_OpenData_sweathouses", "rock_art" => "National_Monuments_Services_Prehistoric_Rock_Art",
            "monuments_to_visit" => "NMSMonumentsToVisit" }.freeze
  WORLD_HERITAGE = [ 0, 2 ].freeze # the layers of UNESCOHeritageSites with the properties; 1 is Brú na Bóinne's buffer zone

  def self.call(...) = new(...).call

  def initialize(smr:, wrecks:, service: HeritageData.new)
    @smr, @wrecks, @service = smr, wrecks, service
  end

  # The number of rows loaded for each source.
  def call
    records = {}
    CSV.foreach(@smr, headers: true, encoding: "bom|utf-8") { |row| records[row["SMRS"]] = smr(row.to_h, "smr") }
    LISTS.each do |list, service|
      @service.records(service).each do |fields|
        record = records[fields["SMRS"]] ||= smr(fields, list)
        record[:lists] |= [ list ]
        record[:raw][list] = fields
        record[:name] ||= fields["NAME"]&.sub(/,\s*(County \S+|Dublin City)\z/, "") # "Trim Castle, County Meath"
        record[:locality] ||= fields["LOCALITY"]
      end
    end
    wrecks = CSV.foreach(@wrecks, headers: true, encoding: "bom|utf-8").map { |row| wreck(row.to_h) }
    heritage = WORLD_HERITAGE.flat_map { |layer| @service.records("UNESCOHeritageSites", layer:) }.map { |fields| world_heritage(fields) }

    Monument.transaction do
      Monument.delete_all
      (records.values + wrecks + heritage).each_slice(5_000) { |rows| Monument.insert_all!(rows) }
    end
    Monument.group(:source).count
  end

  private

  def smr(fields, dataset)
    located = fields["ITM_E"].to_f.nonzero? || fields["ITM_N"].to_f.nonzero?
    row(source: "smr", ref: fields["SMRS"], name: fields["NAME"], kind: fields["MONUMENT_CLASS"] || fields["MONUMENT_T"],
        county: fields["COUNTY"], townland: fields["TOWNLAND"], locality: fields["LOCALITY"],
        latitude: (fields["latitude"] || fields["LATITUDE"] if located), longitude: (fields["longitude"] || fields["LONGITUDE"] if located),
        notes: fields["WEB_NOTES"], citations: fields["REFERENCES_"], url: fields["WEBSITE_LINK"] || fields["WEBSITE_LI"], raw: { dataset => fields })
  end

  def wreck(fields)
    located = fields["DD_Lat"].to_f.nonzero? && fields["DD_Long"].to_f.nonzero?
    row(source: "wreck", ref: fields["Wreck No"], name: fields["Wreck Name"], kind: fields["Classification"].presence || "Unclassified",
        locality: fields["Place of Loss"], latitude: (fields["DD_Lat"] if located), longitude: (fields["DD_Long"] if located),
        year: fields["Date_of_Loss_Year_Only"].to_i.nonzero?, notes: fields["Description"], citations: fields["Record Source"], raw: { "wrecks" => fields })
  end

  def world_heritage(fields)
    row(source: "world_heritage", ref: fields["UNESCO_ID"], name: fields["Name"].to_s.sub(/ Core Boundary\z/, ""), kind: "World Heritage property",
        latitude: fields["latitude"], longitude: fields["longitude"], notes: fields["Descrptn"],
        url: "https://whc.unesco.org/en/list/#{fields['UNESCO_ID']}", raw: { "world_heritage" => fields })
  end

  # Every row has every column, as insert_all needs.
  def row(**values)
    { name: nil, county: nil, townland: nil, locality: nil, year: nil, citations: nil, url: nil, lists: [] }.merge(values)
  end
end

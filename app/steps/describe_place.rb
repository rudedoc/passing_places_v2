# Step 9 of 9. Finds what Wikidata says about a chosen place: the entry that
# gives its Logainm id (Wikidata's property P5097), with its description, kinds,
# Irish name, inception year, a picture and its English Wikipedia article.
#
# This is context for telling a story, never evidence of where one happened:
# the place was chosen from the book's words, in Logainm, and is joined to
# Wikidata by its id only, never by name, so a namesake's history cannot creep
# in. When several entries give the id, the best known (the most Wikipedia
# articles) is kept, and how many there were is saved.
class DescribePlace
  VERSION = "describe-v1"

  def self.call(place, client: Wikidata.new) = new(place, client).call

  def initialize(place, client)
    @place = place
    @client = client
  end

  def call
    WikidataEntry.where(logainm_id: @place.logainm_id).delete_all
    WikidataEntry.create!(logainm_id: @place.logainm_id, describe_version: VERSION, **describe)
  end

  private

  def describe
    rows = @client.entries_for(@place.logainm_id)
    return { status: "none", reason: "No Wikidata entry gives Logainm id #{@place.logainm_id} (#{@place.name})." } if rows.empty?

    items = rows.group_by { |row| row["item"] }
    item, best = items.max_by { |_, group| group.first["links"].to_i }
    value = ->(key) { best.filter_map { |row| row[key] }.first }
    { status: "found", wikidata_id: item.split("/").last, label: value["itemLabel"], description: value["itemDescription"],
      name_ga: value["ga"], kinds: best.filter_map { |row| row["kindLabel"] }.uniq.sort,
      inception: best.filter_map { |row| row["inception"]&.[](/\A-?\d+/) }.min_by(&:to_i), image: best.filter_map { |row| row["image"] }.min,
      wikipedia_url: value["article"], sitelinks: value["links"].to_i, entry_count: items.size, raw: rows,
      reason: items.one? ? "The Wikidata entry giving Logainm id #{@place.logainm_id}." : "The best known of #{items.size} Wikidata entries giving Logainm id #{@place.logainm_id}." }
  rescue Wikidata::Error => error
    { status: "failed", reason: error.message }
  end
end

# A place in Logainm (logainm.ie), by its stable Logainm id: a cached API answer.
class Place < ApplicationRecord
  # Logainm gives some places 0,0 and one a point in Brittany. Such a place is
  # kept, so it is not asked for again, but with no point.
  IRELAND_LAT = 51.3..55.5
  IRELAND_LNG = -10.7..-5.3
  # The last word of a street's own name, less a side ("Mount Street Upper"). A street with
  # none ("Santry Court", "Crinken") is mostly a modern one named after a house or place.
  STREET_WORDS = %w[street lane row road avenue alley quay green place square terrace parade hill strand bridge walk way crescent mall].freeze
  SIDE = /[\s-]+(?:upper|lower|middle|north|south|east|west)\z/i

  has_one :wikidata_entry, primary_key: :logainm_id, foreign_key: :logainm_id

  validates :logainm_id, presence: true, uniqueness: true

  # Writes a place from a Logainm place hash (a search result or a /{id} answer).
  def self.record!(data, retrieved_at: Time.current)
    place = find_or_initialize_by(logainm_id: data.fetch("id"))
    place.update!(attributes_from(data).merge(retrieved_at:))
    place
  end

  def self.attributes_from(data)
    names = Array(data["placenames"])
    point = data.dig("geography", "coordinates", 0)
    in_ireland = point && IRELAND_LAT.cover?(point["latitude"].to_f) && IRELAND_LNG.cover?(point["longitude"].to_f)
    {
      name_en: names.find { |name| name["language"] == "en" && name["main"] }&.dig("wording"),
      name_ga: names.find { |name| name["language"] == "ga" && name["main"] }&.dig("wording"),
      category: data.dig("categories", 0, "nameEN") || "unknown",
      county: Array(data["includedIn"]).find { |parent| parent.dig("category", "id") == "CON" }&.dig("nameEN"),
      accurate: data.dig("geography", "accurate"),
      latitude: (point["latitude"] if in_ireland),
      longitude: (point["longitude"] if in_ireland),
      raw: data
    }
  end

  # The county it is in, or is.
  def county_name = category == "county" ? name : county

  # A name a street has: "Abbey-street", "North Strand", "Mount Street Upper".
  def self.street_name?(name) = name.to_s.squish.sub(SIDE, "").match?(/(?:\A|[\s-])(?:#{STREET_WORDS.join('|')})\z/i)

  # The city the words are the bare name of ("Dublin", "the city of Dublin"), not its county.
  def self.city_named(words)
    name = words.to_s.squish.sub(/\A(?:the\s+)?(?:city\s+of\s+)?/i, "").sub(/\s+city\z/i, "")
    where(category: "city").where("lower(name_en) = ?", name.downcase).first if name.present?
  end

  def name = name_en || name_ga

  # The places Logainm says this one lies in: county, barony, parish, townland.
  # Kilometres to another located place (equirectangular: fine at these distances).
  def kilometres_to(other)
    mean = (latitude + other.latitude).to_f / 2 * Math::PI / 180
    dx = (longitude - other.longitude).to_f * Math.cos(mean)
    Math.hypot(dx, (latitude - other.latitude).to_f) * 111.2
  end

  # Whether Logainm lists the place with this id among those that hold this one.
  def contained_in?(id) = Array(raw["includedIn"]).any? { |parent| parent["id"] == id }

  def containers = Array(raw["includedIn"]).map { |parent| { "name" => parent["nameEN"], "category" => parent.dig("category", "nameEN") } }

  def located? = latitude.present?

  def url = "https://www.logainm.ie/#{logainm_id}.aspx"
end

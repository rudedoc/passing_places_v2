# Logainm's administrative place names (townlands, parishes, towns, baronies,
# counties), read from the Administrative Names file: 68,362 entries. Used to
# count the place names a text mentions, without asking the API.
#
# Source: Digital Repository of Ireland, DOI 10.7486/DRI.j673fb23q, CC BY-SA 4.0
# (logainm.ie, DCU Gaois and the Placenames Branch). The copy in storage was
# downloaded on 19 September 2026.
class PlaceNames
  PATH = Rails.root.join("storage/logainm/administrative_names.tsv")
  LARGE = /town|parish|barony|county|province|city/

  # name → counties holding a place by that name; large: names held by a town or larger.
  def self.default = @default ||= from_file(PATH)

  def self.from_file(path)
    counties = Hash.new { |hash, name| hash[name] = [] }
    large = Set.new
    File.foreach(path).drop(1).each do |line|
      _id, _lat, _lng, county, categories, names = line.chomp.split("\t")
      names.to_s.split(/\s*[;|]\s*/).reject(&:empty?).each do |name|
        counties[name] << county.to_s.sub(/\A\d+ /, "")
        large << name if categories.to_s.match?(LARGE)
      end
    end
    new(counties.transform_values(&:uniq), large)
  end

  def initialize(counties, large)
    @counties = counties
    @large = large
  end

  def counties(name) = @counties.fetch(name, [])

  # Each mention of a place name in the text, longest name first: "Kells" in
  # "Kells Priory". A one-word name that is also an English word ("Trim") counts
  # only mid-sentence and only when a town or larger has it, since "Castle" or
  # "Grange" are mostly just words.
  def mentions(text, dictionary:)
    found = []
    text.scan(/\p{Lu}[\p{Ll}’']+(?:[ -]\p{Lu}[\p{Ll}’']+){0,2}/) do
      match = Regexp.last_match
      words = match[0].split(/[ -]/)
      words.size.downto(1) do |size|
        name = words.first(size).join(" ")
        next unless @counties.key?(name)
        next if size == 1 && dictionary.known?(name) && (sentence_start?(text, match.begin(0)) || !@large.include?(name))

        found << name
        break
      end
    end
    found
  end

  private

  def sentence_start?(text, at) = text[[ at - 3, 0 ].max...at].match?(/(\A|[.!?:;"“\n])\s*\z/)
end

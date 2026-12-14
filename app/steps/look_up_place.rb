# Step 5 of 7. Asks Logainm for every place that answers to a story's place
# name. It tries the name as the book writes it, then plainer forms of it
# ("the Castle of Trim", "Castle of Trim", "Trim"; "St." spelled "Saint", as
# Logainm spells it), then the other names the book gives the place, and stops
# at the first that finds anything. Every name tried is saved. It chooses nothing.
#
# A name the book does not contain is not looked up: the model supplied it,
# and that is not evidence of where anything is.
class LookUpPlace
  VERSION = "lookup-v2"
  GENERIC = %w[castle abbey church churchyard priory friary cathedral monastery house demesne lands fair barrack barracks
               bridge island lake well fort].freeze

  def self.call(story, client: Logainm.new) = new(story, client).call

  def initialize(story, client)
    @story = story
    @client = client
  end

  def call
    Lookup.where(story: @story).delete_all
    Lookup.create!(story: @story, lookup_version: VERSION, **search)
  end

  # Plainer forms of a name, most specific first.
  def self.variants(name)
    name = name.squish
    plain = name.sub(/\Athe\s+/i, "")
    generic = GENERIC.join("|")
    bare = plain.sub(/\A(#{generic})\s+of\s+/i, "").sub(/\s+(#{generic})\z/i, "")
    forms = [ name, plain, bare ]
    forms.flat_map { |form| [ form, form.gsub(/\bSt\.?\s+/, "Saint ") ] }.reject(&:blank?).uniq(&:downcase)
  end

  private

  def search
    return { status: "no_name" } if @story.place_name.blank?
    return { status: "name_not_in_text" } unless @story.place_name_found

    queries = []
    [ @story.place_name, *@story.other_names ].flat_map { |name| self.class.variants(name) }.uniq(&:downcase).each do |query|
      ids = PlaceSearch.logainm_ids_for(query, client: @client)
      queries << { "query" => query, "count" => ids.size }
      return { status: "found", queries:, logainm_ids: ids } if ids.any?
    end
    { status: "not_found", queries: }
  end
end

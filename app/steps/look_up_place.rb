# Step 5 of 8. Asks Logainm for every place that answers to a story's place
# name. It tries the name as the book writes it, then plainer forms of it
# ("the Castle of Trim", "Castle of Trim", "Trim"; "St." spelled "Saint" and
# "Lower Dominick Street" as "Dominick Street Lower", as Logainm spells them),
# then the other names the book gives the place, and stops at the first that
# finds anything. An other name that is the place name made longer ("Lower
# Dominick Street" for "Dominick Street") is the more exact, so it goes first.
# If none is found, it tries the larger place the book puts the story in
# ("Dublin" for Sackville Street): a coarser answer, never a finer one, and
# marked as the larger place so the choice can say so. Every name tried is
# saved. It chooses nothing.
#
# A name the book does not contain is not looked up: the model supplied it,
# and that is not evidence of where anything is.
class LookUpPlace
  VERSION = "lookup-v4"
  GENERIC = %w[castle abbey church churchyard priory friary cathedral monastery house demesne lands fair barrack barracks
               bridge island lake well fort county city].freeze
  SIDES = %w[lower upper middle north south east west].freeze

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
    bare = plain.sub(/\A(#{generic})\s+of\s+/i, "").sub(/\s+(#{generic})\z/i, "").sub(/\A(county|co\.?)\s+/i, "")
    forms = [ name, plain, bare ].flat_map { |form| [ form, form.sub(/\A(#{SIDES.join('|')})\s+(.+)\z/i, '\2 \1') ] }
    forms.flat_map { |form| [ form, form.gsub(/\bSt\.?\s+/, "Saint ") ] }.reject(&:blank?).uniq(&:downcase)
  end

  private

  def search
    return { status: "no_name" } if @story.place_name.blank?
    return { status: "name_not_in_text" } unless @story.place_name_found

    longer, others = Array(@story.other_names).partition { |name| TextMatch.words_in?(@story.place_name, name) }
    queries = []
    ask([ *longer, @story.place_name, *others ], queries) ||
      (@story.within_found && ask([ @story.within ], queries, larger: true)) ||
      { status: "not_found", queries: }
  end

  def ask(names, queries, larger: false)
    names.flat_map { |name| self.class.variants(name) }.uniq(&:downcase).each do |query|
      next if queries.any? { |asked| asked["query"].casecmp?(query) }

      ids = PlaceSearch.logainm_ids_for(query, client: @client)
      queries << { "query" => query, "count" => ids.size }.merge(larger ? { "larger" => true } : {})
      return { status: "found", queries:, logainm_ids: ids } if ids.any?
    end
    nil
  end
end

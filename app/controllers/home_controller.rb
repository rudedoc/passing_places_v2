# The front page: every published story on one map, five stories that show what its marks
# mean, and figures on them all. The stories' records are loaded table by table (preload),
# and only the columns the map shows: joined in one query (includes, which the published
# scope's join on books turns into eager_load) they took 90 seconds for 5,000 stories.
class HomeController < ApplicationController
  # One story for each kind of mark, each judged right by a blind reviewer and short enough
  # to quote whole. One no longer published is left out.
  EXAMPLES = [
    { id: 238, title: "At the spot",
      about: "A dot, when the book names a castle, a church or a bridge that the records can find." },
    { id: 4197, title: "On the street",
      about: "A circle holding the street, when the book names the street and no more." },
    { id: 3629, title: "In the townland",
      about: "A circle as wide as the townland, when that is all the book names." },
    { id: 5653, title: "In the town",
      about: "A circle round the town, when nothing the book names in it can be found." },
    { id: 12666, title: "In the parish",
      about: "A circle as wide as the parish, when that is all the book names." }
  ].freeze

  # The story on the phone in the app's section: judged right, at a site the book names, and
  # short enough for its screen. If it is no longer published the phone shows the road quiet.
  ON_THE_ROAD = 8685

  # Loading every story takes seconds, so the page is kept rendered until they change.
  def show
    @page = Rails.cache.fetch([ "front page", Story.version ], force: !perform_caching) do
      load_page
      render_to_string(partial: "home/page", formats: :html)
    end
  end

  private

  def load_page
    @stories = Story.published.select(:id, :title, :book_id).preload(:pin, :landmark, :rating, choice: :place).order(:id).to_a
    @counts = @stories.map(&:book_id).tally
    @books = Book.where(id: @counts.keys).order(:published_year, :title).to_a
    @places = @stories.map { |story| story.choice.logainm_id }.uniq.size
    @counties = @stories.map { |story| story.choice.place }.filter_map { |place| place.category == "county" ? place.name : place.county }.uniq.size
    examples = Story.published.where(id: EXAMPLES.pluck(:id)).preload(:book, :pin, :landmark, choice: :place).index_by(&:id)
    @examples = EXAMPLES.filter_map { |example| example.merge(story: examples[example[:id]]) if examples[example[:id]] }
    @on_the_road = Story.published.preload(:book, :pin, :landmark, choice: :place).find_by(id: ON_THE_ROAD)
  end
end

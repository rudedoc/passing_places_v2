# The front page: every published story on one map, and the books they come from.
# The stories' records are loaded table by table (preload), and only the columns the map
# shows: joined in one query (includes, which the published scope's join on books turns
# into eager_load) they took 90 seconds for 5,000 stories.
class HomeController < ApplicationController
  def show
    @stories = Story.published.select(:id, :title, :book_id).preload(:pin, :landmark, choice: :place).order(:id).to_a
    @counts = @stories.map(&:book_id).tally
    @books = Book.where(id: @counts.keys).order(:published_year, :title)
  end
end

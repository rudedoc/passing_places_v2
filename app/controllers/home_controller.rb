# The front page: every published story on one map, and the books they come from.
class HomeController < ApplicationController
  def show
    @stories = Story.published.includes(:book, :pin, :landmark, choice: :place).order(:id).to_a
    @counts = @stories.map(&:book_id).tally
    @books = Book.where(id: @counts.keys).order(:published_year, :title)
  end
end

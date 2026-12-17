# Every placed story, one at a time, to mark thumbs up or down: was it put in
# the right place? In book order. Marking or skipping one moves on to the next
# unmarked; a skipped story stays unmarked. The steps never read the marks.
class Admin::ReviewsController < Admin::BaseController
  def index
    @stories = placed
    @first_unmarked = @stories.find { |story| !marked?(story) }
  end

  def show
    stories = placed
    index = stories.index { |story| story.id == params[:story_id].to_i } or raise ActiveRecord::RecordNotFound
    @story = stories[index]
    @position, @total = index + 1, stories.size
    @previous = stories[index - 1] if index.positive?
    @next = stories[index + 1]
    @skip = next_unmarked(stories, index)
    @counts = stories.filter_map { |story| story.review.verdict if marked?(story) }.tally
    @left = stories.count { |story| !marked?(story) }
  end

  def update
    stories = placed
    story = stories.find { |candidate| candidate.id == params[:story_id].to_i } or raise ActiveRecord::RecordNotFound
    review = story.review || story.build_review
    review.update!(verdict: params.require(:verdict), logainm_id: story.choice.logainm_id, precision: story.spot.precision)

    following = next_unmarked(stories, stories.index(story))
    redirect_to following ? admin_review_path(following) : admin_reviews_path, status: :see_other
  end

  private

  # Placed: a pin with a point, or a landmark found. In book order, then where in the book. The
  # books without their texts, which would be loaded once per story.
  def placed
    stories = Story.placed.joins(:book, :passage).preload(:review, :pin, :landmark, choice: :place)
                   .order("books.title", "passages.position", "stories.position").to_a
    books = Book.select(:id, :slug, :title, :rights_status).where(id: stories.map(&:book_id)).index_by(&:id)
    stories.each { |story| story.association(:book).target = books.fetch(story.book_id) }
  end

  # The first unmarked story after this one, going round to the start, if any but this.
  def next_unmarked(stories, index) = stories.rotate(index + 1).find { |story| story != stories[index] && !marked?(story) }

  def marked?(story) = story.review&.judges?(story)
  helper_method :marked?
end

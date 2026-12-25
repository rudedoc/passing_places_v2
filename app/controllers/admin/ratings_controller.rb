# Step 10's page: the band RateStories gave each story the phone can say, from 5 (a set
# piece) to 1 (not a story), with the model's reason; and the stories with none, and why.
# /admin/ratings?band=2, ?outcome=failed, and &book=<slug> for one book's.
class Admin::RatingsController < Admin::BaseController
  SHOWN = 300

  def index
    @books = Rating.joins(story: :book).group("books.slug").count
    @book = params[:book].presence
    ratings = Rating.joins(story: :book)
    ratings = ratings.where(books: { slug: @book }) if @book
    @bands = ratings.where(outcome: "rated").group(:band).count
    @outcomes = ratings.group(:outcome).count
    @band = params[:band].presence&.to_i
    @outcome = params[:outcome].presence
    ratings = ratings.where(band: @band) if @band
    ratings = ratings.where(outcome: @outcome) if @outcome
    @total = ratings.count
    @ratings = ratings.includes(story: %i[book passage]).order(Arel.sql("band DESC NULLS LAST"), :story_id).limit(SHOWN)
  end
end

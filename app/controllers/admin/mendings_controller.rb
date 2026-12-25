# Step 11's page: what MendStories corrected of the scanner's misreadings in the book's
# sentences the phone would say, each correction made or refused and why; the words kept as
# the author's, and those still unknown. /admin/mendings?outcome=mended, ?sayable=no, &book=<slug>.
class Admin::MendingsController < Admin::BaseController
  SHOWN = 300

  def index
    @books = Mending.joins(story: :book).group("books.slug").count
    @book = params[:book].presence
    mendings = Mending.joins(story: :book)
    mendings = mendings.where(books: { slug: @book }) if @book
    @outcomes = mendings.group(:outcome).count
    @unsayable = mendings.unsure.count
    @outcome = params[:outcome].presence
    mendings = mendings.where(outcome: @outcome) if @outcome
    mendings = mendings.unsure if params[:sayable] == "no"
    @total = mendings.count
    @mendings = mendings.includes(story: :book).order(Arel.sql("CASE outcome WHEN 'mended' THEN 0 WHEN 'unchanged' THEN 1 WHEN 'failed' THEN 2 ELSE 3 END"), :story_id).limit(SHOWN)
  end
end

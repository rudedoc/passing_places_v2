# Step 7's page: every story PinPlace put on the map, from every book or, with
# ?book=slug, from one, with the stories it could not put there and why.
class Admin::MapsController < Admin::BaseController
  def show
    pins = Pin.joins(choice: { lookup: { story: :book } }).includes(choice: [ :place, { lookup: { story: :book } } ]).order("stories.id")
    @books = pins.pinned.reorder(nil).group("books.slug").count
    @book = Book.find_by!(slug: params[:book]) if params[:book].present?
    pins = pins.where(books: { id: @book.id }) if @book
    @pins = pins.pinned
    @unpinned = @book ? pins.where(latitude: nil) : Pin.none
    @precisions = @pins.reorder(nil).group(:precision).count
  end
end

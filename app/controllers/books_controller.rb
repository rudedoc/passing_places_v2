# The books the published stories come from, and each one's stories.
class BooksController < ApplicationController
  def index
    @counts = Story.published.group(:book_id).count
    @books = Book.where(id: @counts.keys).order(:published_year, :title)
  end

  def show
    @book = Book.published.find_by!(slug: params[:slug])
    @stories = Story.published.where(book: @book).includes(:pin, :landmark, choice: :place).order(:id).to_a
  end
end

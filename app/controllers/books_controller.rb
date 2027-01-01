# The books the published stories come from, and each one's stories.
class BooksController < ApplicationController
  def index
    @shelf = Bookshelf.new(county: params[:county], decade: params[:decade], sort: params[:sort])
  end

  def show
    @book = Book.published.find_by!(slug: params[:slug])
    @stories = Story.published.where(book: @book).preload(:pin, :landmark, :rating, choice: :place).order(:id).to_a
  end
end

# Every pinned story from every book, on one map.
class MapsController < ApplicationController
  def show
    @pins = Pin.pinned.joins(choice: { lookup: { story: :book } }).includes(choice: [ :place, { lookup: { story: :book } } ]).order("stories.id")
    @books = @pins.reorder(nil).group("books.slug").count
    @pins = @pins.where(books: { slug: params[:book] }) if params[:book].present?
    @precisions = @pins.reorder(nil).group(:precision).count
  end
end

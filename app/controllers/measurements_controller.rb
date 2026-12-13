# Every book's measurements side by side, for choosing which to read.
class MeasurementsController < ApplicationController
  def index
    @books = Book.includes(:measurement).select(&:measurement)
    @sort = MeasureBook::METRICS.key?(params[:sort]) ? params[:sort] : nil
    @books = @sort ? @books.sort_by { |book| -book.measurement.metrics[@sort].to_f } : @books.sort_by { |book| [ book.cleared? ? 0 : 1, book.provider, book.slug ] }
  end
end

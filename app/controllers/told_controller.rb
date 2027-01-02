# The stories at some places, for the panel beside a map of many (crowd_controller.js):
# /told?at[]=1416482&at[]=100002~way/30, each mark by its Story#mark_key. The best few of
# each, or with whole=1 all; of one book with book=slug. A piece of a page, not one to list.
class ToldController < ApplicationController
  PLACES = 40 # marks told at once, at most
  BEST = 3    # stories of each, unless whole
  WHOLE = 60  # and then: the rest are on the place's page

  def show
    keys = Array(params[:at]).grep(String).first(PLACES)
    stories = Story.published.at(keys.map(&:to_i).uniq).preload(:book, :landmark, :rating, :lookup, extraction: :passage, pin: :landmark, choice: :place)
    stories = stories.where(book: Book.published.find_by!(slug: params[:book])) if params[:book].present?
    @told = stories.group_by(&:mark_key).slice(*keys).transform_values { |here| here.sort_by(&:order_told) }
    @most = params[:whole] ? WHOLE : BEST
    response.headers["X-Robots-Tag"] = "noindex"
    render layout: false
  end
end

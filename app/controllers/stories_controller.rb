# A story for reading: what happened, in the book's words, and where.
class StoriesController < ApplicationController
  def show
    @story = Story.published.includes(:book, :pin, :landmark, choice: { place: :wikidata_entry }).find(params[:id])
    @place = @story.choice.place
    @also = Story.published.at(@place.logainm_id).where.not(id: @story.id).includes(:book, :pin, :landmark, choice: :place).order(:id).to_a
  end
end

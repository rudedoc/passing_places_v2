# A place, what Wikidata says of it, and the published stories told of it.
class PlacesController < ApplicationController
  def show
    @place = Place.includes(:wikidata_entry).find_by!(logainm_id: params[:logainm_id])
    @stories = Story.published.at(@place.logainm_id).includes(:book, :pin, :landmark, choice: :place).order(:id).to_a
    raise ActiveRecord::RecordNotFound, "no published story at #{@place.logainm_id}" if @stories.empty?
  end
end

# A Logainm place as cached, and the stories chosen for it.
class Admin::PlacesController < Admin::BaseController
  def show
    @place = Place.find_by!(logainm_id: params[:logainm_id])
    @choices = Choice.where(logainm_id: @place.logainm_id).includes(lookup: { story: :book })
  end
end

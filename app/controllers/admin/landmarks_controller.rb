# The landmarks loaded from outside the books: the National Monuments Service's records
# (monuments) and OpenStreetMap's (osm_features). What each holds, and what lies near a
# place: /admin/landmarks?near=<Logainm id>&metres=1500. No step reads them yet.
class Admin::LandmarksController < Admin::BaseController
  def index
    @sources = Monument.group(:source).count
    @located = Monument.located.group(:source).count
    @lists = Monument.list_counts
    @kinds = OsmFeature.group(:kind).count.sort_by { |_, count| -count }
    @place = Place.find_by(logainm_id: params[:near]) if params[:near].present?
    return unless @place&.located?

    @metres = params.fetch(:metres, 1_500).to_i.clamp(100, 10_000)
    @monuments = Monument.near(@place.latitude, @place.longitude, @metres).limit(400).to_a
    @features = OsmFeature.near(@place.latitude, @place.longitude, @metres).limit(400).to_a
  end
end

# What the phone is told at a point (Encounter): /admin/encounter?lat=53.545&lng=-6.77&course=300&speed=20,
# with every story in reach and why each may or may not be told. A journey's id adds what it
# has told. Below, the journeys the phone has been on.
class Admin::EncountersController < Admin::BaseController
  def show
    @journeys = Journey.order(started_at: :desc).limit(30).to_a
    @journey = Journey.find_by(client_id: params[:journey]) if params[:journey].present?
    return if params[:lat].blank? || params[:lng].blank?

    @encounter = Encounter.new(latitude: params[:lat], longitude: params[:lng], accuracy: params[:accuracy].to_f,
                               speed: params[:speed], course: params[:course], journey: @journey)
    @decision = @encounter.decide
    @ratings = Rating.where(story_id: @encounter.candidates.first(200).map { |candidate| candidate.story.id }).index_by(&:story_id)
  end
end

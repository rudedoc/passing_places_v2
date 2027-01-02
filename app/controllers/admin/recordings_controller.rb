# Step 13's page: what RecordStories had the voice read, to be heard beside its words, and
# why a story has none. /admin/recordings?county=Meath, &outcome=failed.
class Admin::RecordingsController < Admin::BaseController
  SHOWN = 200

  def index
    recordings = Recording.joins(story: { choice: :place })
    @counties = recordings.group("places.county").count.compact
    @county = params[:county].presence
    recordings = recordings.where(places: { county: @county }) if @county
    @outcomes = recordings.group(:outcome).count
    @credits, @seconds = recordings.sum(:credits), recordings.sum(:seconds)
    @outcome = params[:outcome].presence
    recordings = recordings.where(outcome: @outcome) if @outcome
    @total = recordings.count
    @recordings = recordings.includes(story: [ :book, :rating, :stretch, :mending, :pin, :landmark, { extraction: :passage, choice: :place } ])
                            .order(Arel.sql("CASE recordings.outcome WHEN 'failed' THEN 0 WHEN 'recorded' THEN 1 ELSE 2 END"), updated_at: :desc, id: :desc).limit(SHOWN)
  end
end

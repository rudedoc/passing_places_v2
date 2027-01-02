# Step 12's page: the sentences ChooseStretch chose to have read aloud of each story, beside
# those around its quote; what was asked again; and why a story has none.
# /admin/stretches?county=Meath, &outcome=failed.
class Admin::StretchesController < Admin::BaseController
  SHOWN = 200

  def index
    stretches = Stretch.joins(story: { choice: :place })
    @counties = stretches.group("places.county").count.compact
    @county = params[:county].presence
    stretches = stretches.where(places: { county: @county }) if @county
    @outcomes = stretches.group(:outcome).count
    @outcome = params[:outcome].presence
    stretches = stretches.where(outcome: @outcome) if @outcome
    @total = stretches.count
    @stretches = stretches.includes(story: [ :book, :rating, :stretch, :mending, :pin, :landmark, { extraction: :passage, choice: :place } ])
                          .order(Arel.sql("CASE stretches.outcome WHEN 'failed' THEN 0 WHEN 'chosen' THEN 1 ELSE 2 END"), words: :desc, id: :asc).limit(SHOWN)
  end
end

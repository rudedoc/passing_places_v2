# One story traced through every step, from its pin back to its passage.
class Admin::StoriesController < Admin::BaseController
  def show
    @story = Story.includes(:book, extraction: [ :passage, :llm_call ]).find(params[:id])
    @passage = @story.extraction.passage
    @lookup = @story.lookup
    @choice = @lookup&.choice
    @pin = @choice&.pin
    @verdict = Verdicts.rows[@story.id]
    @candidates = @lookup ? @lookup.candidates.to_a.sort_by { |place| place.logainm_id == @choice&.logainm_id ? 0 : 1 } : []
  end
end

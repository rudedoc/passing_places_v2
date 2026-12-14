# One story traced through every step, from its pin back to its passage.
class StoriesController < ApplicationController
  def show
    @story = Story.includes(:book, extraction: [ :passage, :llm_call ]).find(params[:id])
    @passage = @story.extraction.passage
    @lookup = @story.lookup
    @choice = @lookup&.choice
    @pin = @choice&.pin
    @candidates = @lookup ? @lookup.candidates.to_a.sort_by { |place| place.logainm_id == @choice&.logainm_id ? 0 : 1 } : []
    @check = @story.check || Check.new(story: @story)
  end
end

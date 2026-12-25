# RateStories' judgement of a story the phone can say: how worth telling it is to someone
# driving past, as a band from 5 (a set piece) to 1 (not a story), with the model's reason:
# the middle of the bands it gave, asked three times (bands).
# Or why there is none: the call failed, or the phone cannot say the story. It orders what
# the phone tells; it is never evidence of where or whether anything happened.
class Rating < ApplicationRecord
  OUTCOMES = %w[rated failed skipped].freeze
  BANDS = { 5 => "a set piece", 4 => "a good story", 3 => "worth a mention", 2 => "a dry record", 1 => "not a story" }.freeze

  belongs_to :story
  belongs_to :llm_call, optional: true

  validates :outcome, inclusion: { in: OUTCOMES }

  def rated? = outcome == "rated"
  def label = BANDS[band]
  def given = bands.map { |band| band["band"] }
end

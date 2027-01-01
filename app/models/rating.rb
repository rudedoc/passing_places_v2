# RateStories' judgement of a story the phone can say: how worth telling it is to someone
# driving past, as a band from 5 (a set piece) to 1 (not a story), with the model's reason:
# the middle of the bands it gave, asked three times (bands).
# Or why there is none: the call failed, or the phone cannot say the story. It orders what
# the phone tells, and keeps the thin stories, a dry record (2) or not a story (1), off the
# map and the phone (decided 1 January 2027); it is never evidence of where or whether anything happened.
class Rating < ApplicationRecord
  OUTCOMES = %w[rated failed skipped].freeze
  BANDS = { 5 => "a set piece", 4 => "a good story", 3 => "worth a mention", 2 => "a dry record", 1 => "not a story" }.freeze

  LEAST = 3 # the lowest band on the map

  belongs_to :story
  belongs_to :llm_call, optional: true

  validates :outcome, inclusion: { in: OUTCOMES }

  # Those that let their story on the map. One the phone cannot say is not rated, so nothing
  # says it is thin: it is shown. One whose rating failed, like one not rated, waits.
  scope :on_the_map, -> { where(outcome: "rated", band: LEAST..).or(where(outcome: "skipped")) }

  def rated? = outcome == "rated"
  def label = BANDS[band]
  def given = bands.map { |band| band["band"] }
end

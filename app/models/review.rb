# A person's thumbs up or down on where a placed story was put. The steps never
# read it. It keeps the place and precision it judged: when a re-run moves the
# story, the mark no longer applies.
class Review < ApplicationRecord
  VERDICTS = %w[up down].freeze

  belongs_to :story

  validates :verdict, inclusion: { in: VERDICTS }

  def up? = verdict == "up"
  def judges?(story) = story.choice&.logainm_id == logainm_id && story.spot&.precision == precision
end

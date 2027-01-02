# ChooseStretch's choice of the sentences of a passage that tell a story whole: from the one
# that names whom it is of, to what came of it. The phone reads them aloud, in the book's own
# words, in place of the sentence or two around the quote (Telling). Or why there is none, and
# it keeps to those.
class Stretch < ApplicationRecord
  OUTCOMES = %w[chosen failed skipped].freeze
  LONGEST = 350 # words, two minutes and twenty seconds' speaking, for the few that fill it (decided 2 January 2027; 250 until stretch-v4)

  belongs_to :story
  belongs_to :llm_call, optional: true

  validates :outcome, inclusion: { in: OUTCOMES }

  def chosen? = outcome == "chosen"
  def span = starts_at...ends_at
end

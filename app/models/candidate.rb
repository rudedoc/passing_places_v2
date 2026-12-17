# FindBooks's result for one book a target's search turned up: its catalogue
# record, its rank by that record, and whether it was shortlisted or why not.
class Candidate < ApplicationRecord
  OUTCOMES = %w[shortlisted ranked turned_away failed].freeze

  validates :outcome, inclusion: { in: OUTCOMES }

  def shortlisted? = outcome == "shortlisted"
end

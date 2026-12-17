# RankBooks' verdict on a kept candidate: what the model made of its catalogue
# record, the place in the order that gives, and whether it was shortlisted.
class Ranking < ApplicationRecord
  OUTCOMES = %w[shortlisted ranked turned_away failed].freeze

  belongs_to :candidate
  belongs_to :llm_call, optional: true

  validates :outcome, inclusion: { in: OUTCOMES }

  def shortlisted? = outcome == "shortlisted"
end

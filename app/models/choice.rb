# ChoosePlace's decision: the one candidate chosen, or none, the rule that decided
# it, and what happened to every candidate it considered.
class Choice < ApplicationRecord
  belongs_to :lookup
  belongs_to :place, primary_key: :logainm_id, foreign_key: :logainm_id, optional: true
  has_one :pin, dependent: :delete

  def chosen? = logainm_id.present?
end

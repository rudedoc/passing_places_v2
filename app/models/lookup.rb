# LookUpPlace's result: every name it asked Logainm for a story's place, and every
# place Logainm answered (the candidates), in order. It makes no choice.
class Lookup < ApplicationRecord
  belongs_to :story
  has_one :choice, dependent: :delete

  def candidates = Place.where(logainm_id: logainm_ids).in_order_of(:logainm_id, logainm_ids)
end

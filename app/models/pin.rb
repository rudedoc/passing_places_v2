# PinPlace's result: a point on the map, and how precise it is, or a reason there is none.
class Pin < ApplicationRecord
  belongs_to :choice

  scope :pinned, -> { where.not(latitude: nil) }

  def pinned? = latitude.present?
end

# PinPlace's result: a point on the map, and how precise it is, or a reason there is none.
class Pin < ApplicationRecord
  # How far a story may lie from its point, in metres, by its precision. The public map
  # draws a site as a dot and anything vaguer as a circle this wide: the mark is the
  # precision (dark_drive's rule).
  DOUBT = { "site" => 0, "street" => 150, "townland" => 700, "settlement" => 1_200, "city" => 4_000, "feature" => 1_500, "parish" => 3_000, "barony" => 8_000 }.freeze

  belongs_to :choice
  has_one :landmark, dependent: :delete

  scope :pinned, -> { where.not(latitude: nil) }

  def pinned? = latitude.present?

  # The circle the story lies within. Logainm's approximate points add 300 m.
  def radius = DOUBT.fetch(precision, 1_500) + (approximate ? 300 : 0)
end

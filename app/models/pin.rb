# PinPlace's result: a point on the map, and how precise it is, or a reason there is none.
class Pin < ApplicationRecord
  # How far a story may lie from its point, in metres, by its precision. The public map
  # draws a site as a dot and anything vaguer as a circle this wide: the mark is the
  # precision (dark_drive's rule). A street runs 300 m from its point and more; a third of a
  # townland's own monuments lie over 700 m from its point (Mellifont Abbey, 908 m).
  DOUBT = { "site" => 0, "street" => 300, "townland" => 1_000, "settlement" => 1_200, "city" => 4_000, "feature" => 1_500, "parish" => 3_000, "barony" => 8_000 }.freeze

  belongs_to :choice
  has_one :landmark, dependent: :delete

  scope :pinned, -> { where.not(latitude: nil) }

  def pinned? = latitude.present?

  # The circle the story lies within. Logainm's approximate points add 700 m: most are the
  # nearest crossing of the kilometre grid (Tallaght's is ITM 708000, 727000), so the place
  # may be half a square's diagonal away. An approximate site's point is to 100 m: 300 m.
  def radius = DOUBT.fetch(precision, 1_500) + extra

  def extra
    return 0 unless approximate

    precision == "site" ? 300 : 700
  end

  # Pinned in a wider circle than its place's own, around a point Logainm shares among the
  # places of a city or parish.
  def stand_in? = pinned? && precision != PinPlace.precision_of(choice.place&.category)
end

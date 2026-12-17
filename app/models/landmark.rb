# FindLandmark's result for a pin: the landmark the book names inside the pinned place, its
# point from the SMR or OpenStreetMap, or why there is none.
class Landmark < ApplicationRecord
  OUTCOMES = %w[found several none unnamed skipped].freeze

  belongs_to :pin

  scope :found, -> { where(outcome: "found") }

  def found? = outcome == "found"

  # On the map a landmark is a site: a dot, no circle.
  def precision = "site"
  def radius = 0

  # "Trim Castle", or "the churchyard" when no record names it.
  def label = name || "the #{kind}"

  # Whose point it is, as their licences ask.
  def credit
    if source == "smr" then "the National Monuments Service's Sites and Monuments Record, #{ref} (CC BY 4.0)"
    else "OpenStreetMap, #{ref} (© OpenStreetMap contributors, ODbL)"
    end
  end
end

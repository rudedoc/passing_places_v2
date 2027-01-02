# FindLandmark's result for a pin: the landmark, building or street the book names inside the
# pinned place (or, where Logainm gives only a county, in the county), its point from the SMR
# or OpenStreetMap, or why there is none.
class Landmark < ApplicationRecord
  OUTCOMES = %w[found several none unnamed skipped].freeze

  belongs_to :pin

  scope :found, -> { where(outcome: "found") }

  def found? = outcome == "found"

  # On the map a building is a site, a dot; a street is a circle holding its length.
  def precision = radius.zero? ? "site" : "street"

  # "Trim Castle", or "the churchyard" when no record names it.
  # The only one of its kind keeps its record's name off the page: the book does not give it.
  # A record may add where it is after a comma ("Kilkenny Castle, Kilkenny City").
  def label = name && rule != "only_one" ? PlaceName.the(PlaceName.plain(name).sub(/,.*\z/, "")) : "the #{kind}"

  # Whose point it is, as their licences ask.
  def credit
    if source == "smr" then "the National Monuments Service's Sites and Monuments Record, #{ref} (CC BY 4.0)"
    else "OpenStreetMap, #{ref} (© OpenStreetMap contributors, ODbL)"
    end
  end
end

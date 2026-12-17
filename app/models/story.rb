# Something a passage tells that happens at a place, in the book's own words.
# The *_found flags record whether those words really are in the passage.
class Story < ApplicationRecord
  belongs_to :extraction
  belongs_to :book
  has_one :passage, through: :extraction
  has_one :lookup, dependent: :delete
  has_one :choice, through: :lookup
  has_one :pin, through: :choice
  has_one :landmark, through: :pin
  has_one :review, dependent: :delete

  # On the map: at a pin with a point, or at a landmark found in the place, which for a
  # place Logainm gives only as a county is the only point there is.
  scope :placed, -> { joins(:pin).left_joins(:landmark).where("pins.latitude IS NOT NULL OR landmarks.outcome = 'found'") }

  # What the public pages show: stories on the map whose quote is in the book,
  # from books cleared for public release (books.rights_status decides).
  scope :published, -> { placed.joins(:book).where(quote_found: true, books: { rights_status: "public_release" }) }

  # Where the map puts the story: at the landmark its book names, when FindLandmark found
  # one, else at its pin.
  def spot = landmark&.found? ? landmark : pin

  # Stories whose chosen place is this one.
  scope :at, ->(logainm_id) { where(id: Lookup.joins(:choice).where(choices: { logainm_id: }).select(:story_id)) }
end

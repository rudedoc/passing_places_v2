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
  has_one :rating, dependent: :delete
  has_one :mending, dependent: :delete

  # On the map: at a pin with a point, or at a landmark found in the place, which for a
  # place Logainm gives only as a county is the only point there is.
  scope :placed, -> { joins(:pin).left_joins(:landmark).where("pins.latitude IS NOT NULL OR landmarks.outcome = 'found'") }

  # What the public pages show: stories on the map whose quote is in the book,
  # from books cleared for public release (books.rights_status decides).
  scope :published, -> { placed.joins(:book).where(quote_found: true, books: { rights_status: "public_release" }) }

  # Where the map puts the story: at the landmark its book names, when FindLandmark found
  # one, else at its pin.
  def spot = landmark&.found? ? landmark : pin

  # A line of a register, not a story: a day, a parish and a count, as a bishop's
  # visitation book lists them ("13. Skreen, none."; "Nov. 1. Skreene (Rev. Christopher
  # Byrne), 6."). Over all stories (20 December) every quote of this shape was one, all
  # in Cogan's Diocese of Meath.
  REGISTER_LINE = /(?<![\p{L}\d])\d{1,2}\.\s+\p{Lu}[\p{L}'’-]+(?:\s+(?:and\s+)?\p{Lu}[\p{L}'’-]+)*,?\s*(?:\([^)]{0,80}\))?[,.]?\s*(?:\d{1,4}|none)\b/

  def register_line? = quote.to_s.match?(REGISTER_LINE)

  # Stories whose chosen place is this one.
  scope :at, ->(logainm_id) { where(id: Lookup.joins(:choice).where(choices: { logainm_id: }).select(:story_id)) }
end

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
  has_one :stretch, dependent: :delete
  has_one :mending, dependent: :delete
  has_one :recording, dependent: :delete

  # On the map: at a pin with a point, or at a landmark found in the place, which for a
  # place Logainm gives only as a county is the only point there is.
  scope :placed, -> { joins(:pin).left_joins(:landmark).where("pins.latitude IS NOT NULL OR landmarks.outcome = 'found'") }

  # Stories that may go on the map: placed, their quote in the book, from books
  # cleared for public release (books.rights_status decides).
  scope :publishable, -> { placed.joins(:book).where(quote_found: true, books: { rights_status: "public_release" }) }

  # Those, less the stories judged wrong or doubtful where they are now (Verdicts), which
  # come back to be judged again when a step moves them. Steps 10 and 11 read these, so that
  # a story is rated before it is on the map, and a thin one can be rated again.
  scope :trusted, -> { publishable.where.not(id: Verdicts.held_ids) }

  # What the public pages show and the phone tells: those step 10 lets on the map (Rating),
  # not a dry record, a list line, or a story not rated yet.
  scope :published, -> { trusted.where(id: Rating.on_the_map.select(:story_id)) }

  # Changes when anything the public pages show of the stories may have: a step run again,
  # a verdict, or bin/push-data.
  def self.version
    tables = [ Book, Story, Lookup, Choice, Pin, Landmark, Rating, Stretch, Mending, Place ]
    counts = tables.map { |table| table.pick(Arel.sql("count(*)"), Arel.sql("max(#{table.table_name}.updated_at)")).then { |rows, at| [ rows, at&.to_f ] } }
    Digest::SHA256.hexdigest([ counts, Verdicts.file.exist? && Verdicts.file.mtime.to_f ].to_json)
  end

  # Where the map puts the story: at the landmark its book names, when FindLandmark found
  # one, else at its pin.
  def spot = landmark&.found? ? landmark : pin

  # The mark it shares with the stories of its place, or of its landmark there: "7", "7~way/30".
  def mark_key = [ choice.logainm_id, spot.try(:ref) ].compact.join("~")

  # Best first: by step 10's band, one not rated last.
  def order_told = [ -(rating&.band || 0), id ]

  # A line of a register, not a story: a day, a parish and a count, as a bishop's
  # visitation book lists them ("13. Skreen, none."; "Nov. 1. Skreene (Rev. Christopher
  # Byrne), 6."). Over all stories (20 December) every quote of this shape was one, all
  # in Cogan's Diocese of Meath.
  REGISTER_LINE = /(?<![\p{L}\d])\d{1,2}\.\s+\p{Lu}[\p{L}'’-]+(?:\s+(?:and\s+)?\p{Lu}[\p{L}'’-]+)*,?\s*(?:\([^)]{0,80}\))?[,.]?\s*(?:\d{1,4}|none)\b/

  def register_line? = quote.to_s.match?(REGISTER_LINE)

  # Stories whose chosen place is this one.
  scope :at, ->(logainm_id) { where(id: Lookup.joins(:choice).where(choices: { logainm_id: }).select(:story_id)) }
end

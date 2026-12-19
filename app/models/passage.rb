# A run of paragraphs from one chapter of a book, cut by SplitBook.
# start_offset and end_offset locate it in book.text.
class Passage < ApplicationRecord
  belongs_to :book
  has_one :extraction, dependent: :delete

  # A page reference: "i., 32", "p. 214", ", 153 ;".
  REFERENCE = /\b[ivx]{1,4}\.,? ?\d{1,4}\b|\bpp?\. ?\d{1,4}\b|, \d{1,4} ?[;,.]/
  # References per 1,000 characters above which a passage is an index. Over all
  # passages (19 December) prose stays under 9, and every story read from a passage
  # over 12 is an index entry ("Mullingar ... Wesley at, ii., 81, 83 ; glebe, ii., 153").
  INDEX_DENSITY = 12

  scope :prose, -> { where(kind: "prose") }

  def label = "##{position}"

  # An index SplitBook did not tell from prose: a line is a list only if it ends in a number.
  def index? = text.to_s.scan(REFERENCE).size * 1000.0 / [ text.to_s.size, 1 ].max > INDEX_DENSITY
end

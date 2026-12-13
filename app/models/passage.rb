# A run of paragraphs from one chapter of a book, cut by SplitBook.
# start_offset and end_offset locate it in book.text.
class Passage < ApplicationRecord
  belongs_to :book
  has_one :extraction, dependent: :delete

  scope :prose, -> { where(kind: "prose") }

  def label = "##{position}"
end

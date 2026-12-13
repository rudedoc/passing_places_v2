# MeasureBook's result for one book: each metric's value, the evidence behind it,
# and whether the book passed the gates. It belongs to the text it measured, by
# SHA-256: when the text changes, the measurement no longer counts.
class Measurement < ApplicationRecord
  belongs_to :book

  def current? = text_sha256 == Digest::SHA256.hexdigest(book.text.to_s)
end

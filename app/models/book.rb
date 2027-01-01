# A book, as its provider served it (original_text) and as LoadBook prepared it (text).
class Book < ApplicationRecord
  has_many :passages, -> { order(:position) }, dependent: :delete_all
  has_many :extractions, through: :passages
  has_many :stories, -> { order(:id) }
  has_one :measurement, dependent: :delete

  validates :provider, :provider_id, :slug, :title, :rights_status, :original_text, :original_sha256, presence: true

  # Books with a story on the public pages.
  scope :published, -> { where(id: Story.published.select(:book_id)) }

  def to_param = slug

  TITLE = 7 # words of a title said, past its first part

  # Its title as the phone says it, which a listener can take in: without its volume, its
  # subtitle, or the parts past TITLE words ("The battle of the Boyne", not "together with an
  # account based on French and other unpublished records").
  def spoken_title
    main = title.sub(/,\s*(?:vol|part|no)\.?\s.*\z/i, "").sub(/\s*[:;(].*\z/m, "").sub(/(?<!\b\p{Lu})\.\z/, "").gsub(/\bCo\. /, "County ")
    first, *parts = main.split(/(?=, )/)
    parts.each_with_object(+first) { |part, said| (said.split.size + part.split.size - 1) <= TITLE ? said << part : (break said) }
  end

  # The book as the phone names it before its words. The year is when it was published, not
  # written: The Leadbeater Papers came out in 1862, 36 years after Mary Leadbeater died.
  def spoken_credit
    editor = author.to_s[/\A(.+) \(ed\.\)\z/, 1]
    by = editor ? "edited by #{editor}" : ("by #{author}" if author.present? && !author.match?(/anonymous/i))
    "From #{[ spoken_title, by, ("published in #{published_year}" if published_year) ].compact.join(', ')}:"
  end

  def loaded? = text.present?

  # MeasureBook's gate: may this book be read for stories? Yes if its text
  # passed, or if it failed and config/books.yml records why it is read anyway
  # (read_despite_gate). Either holds only for the text that was measured.
  def cleared? = measured? && (measurement.passed? || read_despite_gate.present?)

  def read_by_decision? = cleared? && !measurement.passed?

  def measured? = measurement.present? && measurement.current?

  def gate
    return "not measured" unless measurement
    return "measured text has changed: measure again" unless measurement.current?

    measurement.passed? ? "passed" : "failed: #{measurement.failures.join('; ')}"
  end
end

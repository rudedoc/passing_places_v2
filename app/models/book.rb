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

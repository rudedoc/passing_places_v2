# A book, as its provider served it (original_text) and as LoadBook prepared it (text).
class Book < ApplicationRecord
  has_many :passages, -> { order(:position) }, dependent: :delete_all
  has_many :extractions, through: :passages
  has_many :stories, -> { order(:id) }
  has_one :measurement, dependent: :delete

  validates :provider, :provider_id, :slug, :title, :rights_status, :original_text, :original_sha256, presence: true

  def to_param = slug

  def loaded? = text.present?

  # MeasureBook's gate: may this book be read for stories?
  def cleared? = gate == "passed"

  def gate
    return "not measured" unless measurement
    return "measured text has changed: measure again" unless measurement.current?

    measurement.passed? ? "passed" : "failed: #{measurement.failures.join('; ')}"
  end
end

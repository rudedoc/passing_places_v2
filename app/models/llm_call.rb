# One model call: what was sent, what came back, and what it cost.
class LlmCall < ApplicationRecord
  belongs_to :subject, polymorphic: true, optional: true

  scope :today, -> { where(created_at: Time.current.all_day) }

  def self.spent_today_usd = today.sum(:cost_micros) / 1_000_000.0

  def cost_usd = cost_micros / 1_000_000.0

  # The model's answer as text, and parsed.
  def answer
    content = response&.dig("choices", 0, "message", "content")
    content.is_a?(Array) ? content.filter_map { |block| block["text"] }.join : content
  end

  def answer_json = JSON.parse(answer.to_s)
end

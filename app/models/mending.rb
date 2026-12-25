# MendStories' proofreading of the book's sentences the phone would say of a story: the
# text with what the scanner misread corrected ("tlie" for "the"), never what the author
# wrote. Each correction the model proposed is kept, made or refused with why; so are the
# words the dictionary does not know that the model kept as the author's ("daimhliag",
# "majestie"), and those still unknown, which keep the phone from saying it.
class Mending < ApplicationRecord
  OUTCOMES = %w[mended unchanged failed skipped].freeze

  belongs_to :story
  belongs_to :llm_call, optional: true

  validates :outcome, inclusion: { in: OUTCOMES }

  # Read, but still holding a word nobody vouched for: not said.
  scope :unsure, -> { where(outcome: %w[mended unchanged]).where("jsonb_array_length(unknown) > 0") }

  def read? = outcome.in?(%w[mended unchanged])
  def sayable? = read? && unknown.empty?
  def made = fixes.select { |fix| fix["outcome"] == "made" }
  def refused = fixes.reject { |fix| fix["outcome"] == "made" }
end

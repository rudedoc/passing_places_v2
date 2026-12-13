# ExtractStories' reading of one passage: the model call and the stories it found.
# A passage that holds no story still has a read extraction, with no stories.
class Extraction < ApplicationRecord
  belongs_to :passage
  belongs_to :llm_call, optional: true
  has_many :stories, -> { order(:position) }, dependent: :delete_all

  scope :read, -> { where(status: "read") }
  scope :failed, -> { where(status: "failed") }

  def read? = status == "read"
end

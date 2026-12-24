# A journey the phone is on, from Start to End, named by the phone's own random id: the
# stories it has told, in order, so that none is told twice, and when it may speak again.
# Where the phone has been is not kept.
class Journey < ApplicationRecord
  ID = /\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/

  validates :client_id, format: ID, uniqueness: true
  validates :started_at, presence: true

  def finished? = finished_at.present?

  def status = finished? ? "finished" : "active"

  def stories = Story.where(id: story_ids).index_by(&:id).values_at(*story_ids).compact
end

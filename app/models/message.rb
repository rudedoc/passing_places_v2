# A note from the contact page: kept to be read (/admin/messages) and answered by email,
# and no longer than the year the privacy page promises.
class Message < ApplicationRecord
  KEPT = 1.year

  validates :name, presence: true, length: { maximum: 100 }
  validates :email, presence: true, length: { maximum: 200 }, format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :body, length: { in: 10..5_000 }

  def self.delete_old = where(created_at: ...KEPT.ago).delete_all
end

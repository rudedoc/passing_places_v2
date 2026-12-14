# Something a passage tells that happens at a place, in the book's own words.
# The *_found flags record whether those words really are in the passage.
class Story < ApplicationRecord
  belongs_to :extraction
  belongs_to :book
  has_one :passage, through: :extraction
  has_one :lookup, dependent: :delete
  has_one :check, dependent: :delete
  has_one :choice, through: :lookup
  has_one :pin, through: :choice
end

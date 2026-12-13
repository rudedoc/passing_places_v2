# A name asked of Logainm, and every place it answered, in its order. A name is
# asked once; later lookups read the answer from here.
class PlaceSearch < ApplicationRecord
  validates :query, presence: true, uniqueness: true

  def self.normalize(name) = name.to_s.squish.downcase

  def self.logainm_ids_for(name, client: Logainm.new)
    query = normalize(name)
    return [] if query.blank?

    (find_by(query:) || ask(query, client)).logainm_ids
  end

  def self.ask(query, client)
    answer = client.search(query)
    transaction do
      answer["results"].each { |data| Place.record!(data) }
      create!(query:, logainm_ids: answer["results"].map { |data| data["id"] }, total_count: answer["totalCount"], retrieved_at: Time.current)
    end
  end
end

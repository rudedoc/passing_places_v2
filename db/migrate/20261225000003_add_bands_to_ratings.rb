# Every band the model gave a story, of which the rating keeps the middle (rate-v3).
class AddBandsToRatings < ActiveRecord::Migration[8.1]
  def change
    add_column :ratings, :bands, :jsonb, default: [], null: false
  end
end

# extract-v3: the model commits to what happened, and passes on any other names
# the passage gives the place (kept only if found in the book).
class AddHappenedAndOtherNamesToStories < ActiveRecord::Migration[8.1]
  def change
    add_column :stories, :happened, :text
    add_column :stories, :other_names, :string, array: true, default: [], null: false
  end
end

# A story the book places in a street or lane, finer than its town.
class AddStreetToCheckPrecisions < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :checks, "precision IN ('site', 'townland', 'settlement', 'parish', 'barony', 'county')", name: "checks_precision"
    add_check_constraint :checks, "precision IN ('site', 'street', 'townland', 'settlement', 'parish', 'barony', 'county')", name: "checks_precision"
  end
end

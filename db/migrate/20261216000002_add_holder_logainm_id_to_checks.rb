# For a place Logainm lacks (a hotel, an abbey), the Logainm place that holds
# it, so a choice can be scored against something: Dawson Street for the Royal
# Hibernian Hotel, Trim for its Grey Friary.
class AddHolderLogainmIdToChecks < ActiveRecord::Migration[8.1]
  def change
    add_column :checks, :holder_logainm_id, :integer
    add_check_constraint :checks, "holder_logainm_id IS NULL OR place_answer = 'not_in_logainm'", name: "checks_holder_logainm_id"
  end
end

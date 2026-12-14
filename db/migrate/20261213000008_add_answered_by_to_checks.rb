# Who gave the answers: a person, or Claude when asked to answer the obvious
# ones. Saving the form makes them a person's.
class AddAnsweredByToChecks < ActiveRecord::Migration[8.1]
  def change
    add_column :checks, :answered_by, :string, null: false, default: "person"
    add_check_constraint :checks, "answered_by IN ('person', 'claude')", name: "checks_answered_by"
  end
end

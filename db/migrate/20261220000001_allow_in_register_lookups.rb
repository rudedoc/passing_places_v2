# LookUpPlace does not look up a story whose quote is a line of a register (Story#register_line?).
class AllowInRegisterLookups < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :lookups, "status IN ('found', 'not_found', 'no_name', 'name_not_in_text', 'in_index')", name: "lookups_status"
    add_check_constraint :lookups, "status IN ('found', 'not_found', 'no_name', 'name_not_in_text', 'in_index', 'in_register')", name: "lookups_status"
  end
end

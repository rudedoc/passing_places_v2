# What LoadScan changed in a scanned book's text, counted with examples, so the
# Text page can show it.
class AddLoadReportToBooks < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :load_report, :jsonb, null: false, default: {}
  end
end

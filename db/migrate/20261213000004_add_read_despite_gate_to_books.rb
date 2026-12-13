# Why a book that failed MeasureBook's gate is read anyway: a judgement recorded
# in config/books.yml, so that it shows on the book's pages.
class AddReadDespiteGateToBooks < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :read_despite_gate, :text
  end
end

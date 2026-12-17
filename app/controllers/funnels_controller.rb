# How it works: from the books to the map, step by step, in figures.
class FunnelsController < ApplicationController
  def show
    @funnel = Funnel.new
    @sections = @funnel.sections
    @next_books = @funnel.next_books
  end
end

# A story set outside Ireland: no Irish gazetteer could place it, so it is
# kept apart from places Logainm lacks.
class AddAbroadToCheckPlaceAnswers < ActiveRecord::Migration[8.1]
  def change
    remove_check_constraint :checks, "place_answer IN ('logainm', 'not_in_logainm', 'nowhere', 'unsure')", name: "checks_place_answer"
    add_check_constraint :checks, "place_answer IN ('logainm', 'not_in_logainm', 'abroad', 'nowhere', 'unsure')", name: "checks_place_answer"
  end
end

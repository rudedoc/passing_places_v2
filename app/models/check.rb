# A person's answers for one story: is it a story, where does it happen, and how
# precisely does the book say so? Only these answers count when the steps are
# scored; the place is kept as a Logainm id, so it outlasts any re-choosing.
# answered_by is "claude" for answers Claude was asked to give (stories plainly
# set abroad); saving the form makes them a person's. For a place Logainm
# lacks, the answer names the Logainm place that holds it (the street of a
# hotel, the town of an abbey), and the choice is scored against that.
class Check < ApplicationRecord
  PLACE_ANSWERS = {
    "logainm" => "a place in Logainm",
    "not_in_logainm" => "a place in Ireland that Logainm lacks",
    "abroad" => "a place outside Ireland",
    "nowhere" => "nowhere in particular: the book does not say where",
    "unsure" => "unsure"
  }.freeze
  PRECISIONS = {
    "site" => "a spot: a castle, church, well or house",
    "street" => "a street or lane",
    "townland" => "a townland",
    "settlement" => "a town or village",
    "parish" => "a parish",
    "barony" => "a barony",
    "county" => "a county or larger"
  }.freeze

  # Claude's answers that it marked unsure, until a person saves them.
  scope :awaiting_review, -> { where(answered_by: "claude").where("note LIKE 'Unsure%'") }

  belongs_to :story
  belongs_to :place, primary_key: :logainm_id, foreign_key: :logainm_id, optional: true
  belongs_to :holder, class_name: "Place", primary_key: :logainm_id, foreign_key: :holder_logainm_id, optional: true

  validates :is_story, inclusion: { in: [ true, false ], message: "needs an answer" }
  validates :place_answer, inclusion: { in: PLACE_ANSWERS.keys, message: "needs an answer" }, if: :is_story?
  validates :logainm_id, presence: { message: "needs a Logainm place" }, if: -> { place_answer == "logainm" }
  validates :holder_logainm_id, presence: { message: "needs the Logainm place that holds it" }, if: -> { place_answer == "not_in_logainm" }
  validates :precision, inclusion: { in: PRECISIONS.keys }, allow_nil: true
  validates :answered_by, inclusion: { in: %w[person claude] }

  def by_claude? = answered_by == "claude"

  NEAR_KM = 3

  # The current choice measured against this answer, or against the place that
  # holds it if Logainm lacks it. "coarse": the steps chose a larger place that
  # holds the answer; "too precise": one inside it; "near": another place within
  # 3 km (a village's point in the next parish, say).
  def verdict
    return "not a story" unless is_story

    chosen = story.choice&.place
    case place_answer
    when "logainm" then logainm_verdict(place, chosen)
    when "not_in_logainm" then logainm_verdict(holder, chosen)
    when "unsure" then "unsure"
    else chosen ? "wrong" : "rightly none"
    end
  end

  private

  def logainm_verdict(answer, chosen)
    if chosen.nil? then "missed"
    elsif chosen.logainm_id == answer.logainm_id then "right"
    elsif answer.contained_in?(chosen.logainm_id) then "coarse"
    elsif chosen.contained_in?(answer.logainm_id) then "too precise"
    elsif chosen.located? && answer.located? && chosen.kilometres_to(answer) <= NEAR_KM then "near"
    else "wrong"
    end
  end
end

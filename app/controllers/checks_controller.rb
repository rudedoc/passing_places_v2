# The hand-check: the answers for each story, and how the current choices
# measure against them. show=unsure lists Claude's answers awaiting review.
class ChecksController < ApplicationController
  # Tests put a stand-in here, as they do for the steps' client:.
  class_attribute :logainm, default: -> { Logainm.new }

  def index
    @stories = Story.includes(:book, check: [ :place, :holder ], lookup: { choice: :place }).order(:book_id, :id)
    @book = Book.find_by!(slug: params[:book]) if params[:book].present?
    @stories = @stories.where(book: @book) if @book
    @unsure = params[:show] == "unsure"
    @stories = @stories.joins(:check).merge(Check.awaiting_review) if @unsure
    @next = next_story
    @awaiting = Check.awaiting_review.count
  end

  def update
    story = Story.find(params[:story_id])
    check = Check.find_or_initialize_by(story:)
    check.assign_attributes(answers)
    if check.save
      following = next_story(after: story)
      redirect_to following ? story_path(following, anchor: "check") : checks_path, notice: "Saved the check of “#{story.title}”."
    else
      redirect_to story_path(story, anchor: "check"), alert: "Not saved: #{check.errors.full_messages.to_sentence}."
    end
  rescue Logainm::Error => error
    redirect_to story_path(story, anchor: "check"), alert: "Not saved: Logainm could not give that place (#{error.message[0, 120]})."
  end

  private

  # The form gives where as "logainm:<id>", "other" (with a Logainm id or link
  # typed in), "not_in_logainm" (with the Logainm place that holds it),
  # "nowhere" or "unsure".
  def answers
    given = params.require(:check).permit(:is_story, :where, :other_logainm, :holder_logainm, :place_note, :precision, :note)
    kind, id = given[:where].to_s.split(":")
    id = given[:other_logainm].to_s[/\d+/] if kind == "other"
    { is_story: { "yes" => true, "no" => false }[given[:is_story]], place_answer: kind == "other" ? "logainm" : kind.presence,
      logainm_id: (place_for(id)&.logainm_id if %w[logainm other].include?(kind)),
      holder_logainm_id: (place_for(given[:holder_logainm].to_s[/\d+/])&.logainm_id if kind == "not_in_logainm"),
      place_note: given[:place_note].presence, precision: given[:precision].presence, note: given[:note].presence,
      answered_by: "person" }
  end

  # A Logainm place by id, asked of Logainm if it is not yet cached.
  def place_for(id)
    return if id.blank?

    Place.find_by(logainm_id: id) || Place.record!(logainm.call.place(id))
  end

  # The next story to look at: one not yet checked, else one whose answer
  # Claude marked unsure.
  def next_story(after: nil)
    [ Story.where.missing(:check), Story.joins(:check).merge(Check.awaiting_review) ].each do |scope|
      scope = scope.order(:book_id, :id)
      found = (after && scope.where("(stories.book_id, stories.id) > (?, ?)", after.book_id, after.id).first) || scope.first
      return found if found
    end
    nil
  end
end

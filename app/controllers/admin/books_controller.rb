# Each action shows one step's output for one book.
class Admin::BooksController < Admin::BaseController
  before_action :set_book, except: :index

  def index
    @books = Book.includes(:measurement).order(:id)
    @counts = {
      passages: Passage.prose.group(:book_id).count,
      read: Extraction.read.joins(:passage).group("passages.book_id").count,
      failed: Extraction.failed.joins(:passage).group("passages.book_id").count,
      stories: Story.group(:book_id).count,
      found: Lookup.where(status: "found").joins(:story).group("stories.book_id").count,
      chosen: Choice.where.not(logainm_id: nil).joins(lookup: :story).group("stories.book_id").count,
      pinned: Pin.pinned.joins(choice: { lookup: :story }).group("stories.book_id").count
    }
    @spent = LlmCall.sum(:cost_micros) / 1_000_000.0
  end

  # Step 1: the text, as loaded.
  def show; end

  # Step 2: how clean the text is, and the gate's verdict.
  def measure
    @measurement = @book.measurement
  end

  # Step 3: the passages.
  def passages
    @passages = @book.passages.includes(extraction: :stories)
    @kinds = @book.passages.reorder(nil).group(:kind).count
    @passages = @passages.where(kind: params[:kind]) if params[:kind].present?
  end

  # Step 4: the stories found in each passage.
  def stories
    @passages = @book.passages.prose.includes(extraction: [ :llm_call, :stories ])
    @stories = @book.stories
    @flag = params[:flag]
  end

  # Step 5: what Logainm answered for each story's place name.
  def lookups
    @lookups = Lookup.joins(:story).where(stories: { book_id: @book.id }).includes(:story).order("stories.id")
    @statuses = @lookups.reorder(nil).group(:status).count
    @lookups = @lookups.where(status: params[:status]) if params[:status].present?
    @places = Place.where(logainm_id: @lookups.flat_map(&:logainm_ids)).index_by(&:logainm_id)
  end

  # Step 6: the place chosen for each story, and why.
  def choices
    @choices = Choice.joins(lookup: :story).where(stories: { book_id: @book.id }).includes(:place, lookup: :story).order("stories.id")
    @rules = @choices.reorder(nil).group(:rule).count
    @choices = @choices.where(rule: params[:rule]) if params[:rule].present?
  end

  # Step 7, the pins, is the map (MapsController).

  # Step 9: what Wikidata says about each chosen place.
  # Step 8: the landmark each pinned story's book names, found or not.
  def landmarks
    @landmarks = Landmark.joins(pin: { choice: { lookup: :story } }).where(stories: { book_id: @book.id })
                         .includes(pin: { choice: [ :place, { lookup: :story } ] }).order("stories.id")
    @outcomes = @landmarks.reorder(nil).group(:outcome).count
    @landmarks = @landmarks.where(outcome: params[:outcome]) if params[:outcome].present?
  end

  def wikidata
    choices = Choice.where.not(logainm_id: nil).joins(lookup: :story).where(stories: { book_id: @book.id }).includes(place: :wikidata_entry, lookup: :story)
    @places = choices.group_by(&:place).sort_by { |place, _| place.name.to_s }
    @statuses = @places.map { |place, _| place.wikidata_entry&.status || "not described" }.tally
    @places = @places.select { |place, _| (place.wikidata_entry&.status || "not described") == params[:status] } if params[:status].present?
  end

  private

  def set_book
    @book = Book.find_by!(slug: params[:slug])
  end
end

# The books page: the published books, filtered by a county they are about and the decade
# they were published in, sorted, with figures on the books the filters leave. A book of no
# counties is about all of Ireland. A filter's choices are counted within the other filter.
class Bookshelf
  ALL_IRELAND = "All of Ireland"
  SORTS = { "year" => "oldest first", "stories" => "most stories", "title" => "title" }.freeze

  Spot = Struct.new(:logainm_id, :name, :stories, :books)

  attr_reader :county, :decade, :sort

  def initialize(county: nil, decade: nil, sort: nil)
    @all = Book.published.order(:published_year, :title).to_a
    @county = county if @all.any? { |book| counties_of(book).include?(county) }
    @decade = decade.to_i if decade.to_s.match?(/\A\d{4}\z/) && @all.any? { |book| decade_of(book) == decade.to_i }
    @sort = SORTS.key?(sort) ? sort : "year"
  end

  def filtered? = county || decade

  # Each county the books are about, with how many, in the decade chosen; All of Ireland last.
  def counties
    tally = matching(decade:).flat_map { |book| counties_of(book) }.tally
    tally.sort_by { |name, count| [ name == ALL_IRELAND ? 1 : 0, -count, name ] }.to_h
  end

  # Each decade the books were published in, with how many, about the county chosen.
  def decades = matching(county:).filter_map { |book| decade_of(book) }.tally.sort.to_h

  # How many books the other filter leaves: a filter's "all".
  def any_county = matching(decade:).size
  def any_decade = matching(county:).size

  def books
    @books ||= begin
      kept = matching(county:, decade:)
      case sort
      when "stories" then kept.sort_by { |book| [ -counts[book.id], book.title ] }
      when "title" then kept.sort_by { |book| book.title.sub(/\A(?:The|A|An)\s+/i, "") }
      else kept
      end
    end
  end

  # Every published book's count of published stories.
  def counts = @counts ||= Story.published.group(:book_id).count

  def stories = books.sum { |book| counts[book.id] }
  def years = books.filter_map(&:published_year).minmax.compact.uniq
  def oldest = books.select(&:published_year).min_by(&:published_year)
  def most_stories = books.max_by { |book| counts[book.id] }
  def proofread = books.count { |book| book.provider == "gutenberg" }

  # The places the books' stories are at, most stories first.
  def places
    @places ||= begin
      scope = Story.published.where(book_id: books.map(&:id))
      stories = scope.group("choices.logainm_id").count
      per_book = scope.group("choices.logainm_id").distinct.count(:book_id)
      names = Place.where(logainm_id: stories.keys).to_h { |place| [ place.logainm_id, place.name ] }
      stories.sort_by { |id, count| [ -count, names[id].to_s ] }.map { |id, count| Spot.new(id, names[id], count, per_book[id]) }
    end
  end

  # The place the most books tell of, and the counties the stories lie in.
  def widest = places.max_by { |place| [ place.books, place.stories ] }
  def story_counties = Story.published.where(book_id: books.map(&:id)).joins(choice: :place).distinct.count("places.county")

  # The fewest books that hold half the stories.
  def half
    total = 0
    books.map { |book| counts[book.id] }.sort.reverse.take_while { |count| (total += count) - count < stories / 2.0 }.size
  end

  private

  def matching(county: nil, decade: nil)
    @all.select { |book| (!county || counties_of(book).include?(county)) && (!decade || decade_of(book) == decade) }
  end

  def counties_of(book) = book.counties.presence || [ ALL_IRELAND ]
  def decade_of(book) = book.published_year && book.published_year / 10 * 10
end

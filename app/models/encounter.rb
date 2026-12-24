# What the phone is told at a point: the published story whose mark is nearest, within
# reach, and not behind a traveller who is moving; never one this journey has told, nor
# one of a place it has told of. Or why the road is quiet. The phone speaks where the story
# is, as no closer than its mark, then the story's summary, then the book's own words.
# The mark it draws is the story's own: a dot or a circle as wide as the doubt.
class Encounter
  VERSION = "encounter-v1"

  REACH = 2_000            # metres from the traveller to the edge of a mark
  WIDEST = 9_000           # metres: the widest mark (a barony, approximate), for the search box
  AHEAD = 100              # degrees either side of the heading that are not behind
  MOVING = 3.0             # metres a second: slower, and the heading is not trusted
  FRESH = 30.seconds       # an older position is stale
  STEADY = 100             # metres: a position less accurate than this is not used
  GAP = 45.seconds         # quiet after a story, beyond the time it takes to say
  WORDS_PER_SECOND = 2.5   # how fast the phone speaks, for that time

  Candidate = Struct.new(:story, :spot, :metres, :edge, :bearing, :why_not, keyword_init: true)
  Decision = Struct.new(:candidate, :reason, :lead_in, :relation, :text, keyword_init: true) do
    def story = candidate&.story
  end

  def initialize(latitude:, longitude:, accuracy: 0, speed: nil, course: nil, measured_at: Time.current, journey: nil, now: Time.current)
    @latitude, @longitude, @accuracy = latitude.to_f, longitude.to_f, accuracy.to_f
    @course = course.to_f if course.present? && speed.to_f >= MOVING
    @measured_at, @journey, @now = measured_at, journey, now
  end

  def decide
    return Decision.new(reason: "stale_fix") if @measured_at < @now - FRESH
    return Decision.new(reason: "poor_accuracy") if @accuracy > STEADY
    return Decision.new(reason: "minimum_start_gap") if @journey&.quiet_until&.>(@now)

    chosen = candidates.find { |candidate| candidate.why_not.nil? }
    return Decision.new(reason: "nothing_nearby") unless chosen

    lead_in, relation = placing(chosen)
    Decision.new(candidate: chosen, lead_in:, relation:, text: words(chosen, lead_in))
  end

  # Every published story with a mark within reach, nearest edge first, each with why it
  # may not be told.
  def candidates
    @candidates ||= nearby.map { |story| candidate(story) }.select { |candidate| candidate.edge <= REACH }
                          .sort_by { |candidate| [ candidate.edge, candidate.spot.radius, candidate.story.id ] }
                          .each { |candidate| candidate.why_not = why_not(candidate) }
  end

  # How long the phone will be speaking, and the quiet after it.
  def self.quiet_after(text, now: Time.current) = now + (text.split.size / WORDS_PER_SECOND).seconds + GAP

  private

  def nearby
    north, south = @latitude + degrees(REACH + WIDEST), @latitude - degrees(REACH + WIDEST)
    east, west = @longitude + degrees(REACH + WIDEST) / Math.cos(radians(@latitude)), @longitude - degrees(REACH + WIDEST) / Math.cos(radians(@latitude))
    box = "BETWEEN :south AND :north AND %s.longitude BETWEEN :west AND :east"
    Story.published.where("(pins.latitude #{box % 'pins'}) OR (landmarks.outcome = 'found' AND landmarks.latitude #{box % 'landmarks'})",
                          north:, south:, east:, west:).preload(:book, :pin, :landmark, choice: :place)
  end

  def candidate(story)
    spot = story.spot
    metres = distance(spot.latitude.to_f, spot.longitude.to_f)
    Candidate.new(story:, spot:, metres:, edge: [ metres - spot.radius, 0 ].max, bearing: bearing(spot.latitude.to_f, spot.longitude.to_f))
  end

  def why_not(candidate)
    return "told on this journey" if told_stories.include?(candidate.story.id)
    return "its place told of on this journey" if told_places.include?(candidate.story.choice.logainm_id)
    "behind" if candidate.bearing && candidate.bearing.abs > AHEAD && !inside?(candidate)
  end

  def told_stories = @journey&.story_ids || []

  def told_places
    @told_places ||= told_stories.empty? ? [] : Choice.joins(:lookup).where(lookups: { story_id: told_stories }).pluck(:logainm_id)
  end

  def inside?(candidate) = candidate.metres <= candidate.spot.radius + @accuracy

  def placing(candidate)
    return [ "Around here,", "here" ] if inside?(candidate)
    return [ "Ahead,", "ahead" ] if candidate.bearing&.abs&.<=(45)

    [ "Nearby,", "nearby" ]
  end

  def words(candidate, lead_in)
    story = candidate.story
    where = CGI.unescapeHTML(ApplicationController.helpers.where_words(story, link: false).to_str)
    where = where.sub(/\A\p{Lu}/, &:downcase)
    book = story.book
    said = book.author.present? && !book.author.match?(/anonymous/i) ? "As #{book.author} wrote in #{book.published_year}:" : "As #{ApplicationController.helpers.short_title(book)} has it:"
    [ "#{lead_in} #{where}.", story.summary.to_s.strip.presence, "#{said} “#{story.quote.strip}”" ].compact.join(" ")
  end

  def distance(latitude, longitude)
    a = Math.sin(radians(latitude - @latitude) / 2)**2 + Math.cos(radians(@latitude)) * Math.cos(radians(latitude)) * Math.sin(radians(longitude - @longitude) / 2)**2
    2 * 6_371_008.8 * Math.asin(Math.sqrt(a))
  end

  # The bearing to a point from the traveller's heading, -180 to 180, right positive; nil
  # without a heading to trust.
  def bearing(latitude, longitude)
    return unless @course

    y = Math.sin(radians(longitude - @longitude)) * Math.cos(radians(latitude))
    x = Math.cos(radians(@latitude)) * Math.sin(radians(latitude)) - Math.sin(radians(@latitude)) * Math.cos(radians(latitude)) * Math.cos(radians(longitude - @longitude))
    ((Math.atan2(y, x) * 180 / Math::PI) - @course + 540) % 360 - 180
  end

  def degrees(metres) = metres / 111_320.0
  def radians(degrees) = degrees * Math::PI / 180
end

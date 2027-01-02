# What the phone is told at a point: of the published stories whose marks are within
# reach and not behind a traveller who is moving, the most worth telling by RateStories'
# band (a good story or set piece, then worth a mention; a dry record, and one rated not a
# story, are not published); of those the longest, in steps of LENGTHS words, for the driver has
# time; then the tightest mark (a site before a street, a townland, a town or a parish), then
# the nearest. Never one over in SHORTEST words, about twenty seconds, which is a headline and
# keeps the road quiet for a longer one; nor one this
# journey has told, nor one of a place it has told of, nor of a place of the same name
# near it (Dunboyne the town and Dunboyne the townland), nor one whose words it has read out
# with another's (ChooseStretch), nor one the phone cannot say (Telling), which says the book's sentences as MendStories corrected them of the scanner's
# misreadings. Or why the road is quiet. The mark it draws is the story's own: a dot or a
# circle as wide as the doubt.
class Encounter
  VERSION = "encounter-v12"

  REACH = 2_000            # metres from the traveller to the edge of a mark
  WIDEST = 9_000           # metres: the widest mark (a barony, approximate), for the search box
  AHEAD = 100              # degrees either side of the heading that are not behind
  MOVING = 3.0             # metres a second: slower, and the heading is not trusted
  FRESH = 30.seconds       # an older position is stale
  STEADY = 100             # metres: a position less accurate than this is not used
  GAP = 45.seconds         # quiet after a story, beyond the time it takes to say
  WORDS_PER_SECOND = 2.5   # how fast the phone speaks, for that time
  SHORTEST = 55            # words, all that is said with where it is and the book: 22 seconds
  LENGTHS = 50             # words: stories are as long as each other within these steps
  NAMESAKE = 10_000        # metres within which a place of a told place's name is the same place
  # The order of RateStories' bands: 5 and 4 together, where the model and blind reviewers
  # differed most (FINDINGS); then worth a mention. Lower bands are not on the map (Rating).
  WORTH = { 5 => 0, 4 => 0, 3 => 1, nil => 1 }.freeze

  # Why a candidate may not be told is asked only when it is reached: a city has a thousand.
  Candidate = Struct.new(:story, :spot, :metres, :edge, :bearing, :encounter, keyword_init: true) do
    def why_not = defined?(@why_not) ? @why_not : (@why_not = encounter.why_not(self))
  end
  Decision = Struct.new(:candidate, :reason, :relation, :text, keyword_init: true) do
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

    Decision.new(candidate: chosen, relation: relation(chosen), text: Telling.new(chosen.story).text)
  end

  # Every published story with a mark within reach, the most worth telling first, then the
  # longest, then the tightest mark, then the nearest edge.
  def candidates
    @candidates ||= nearby.map { |story| candidate(story) }.select { |candidate| candidate.edge <= REACH }
                          .sort_by { |candidate| [ worth(candidate), -length(candidate), candidate.spot.radius, candidate.edge, candidate.story.id ] }
  end

  def worth(candidate) = WORTH.fetch(candidate.story.rating&.then { |rating| rating.band if rating.rated? })

  # How long its words are, in steps: of the sentences chosen for it, or until then of its quote,
  # which are at hand; its passage is read only for a candidate that is reached.
  def length(candidate)
    story = candidate.story
    (story.stretch&.chosen? ? story.stretch.words : story.quote.to_s.split.size) / LENGTHS
  end

  def why_not(candidate)
    story = candidate.story
    return "told on this journey" if told_stories.include?(story.id)
    return "its place told of on this journey" if told.any? { |other| place_of(other) == place_of(story) }
    return "a place of its name told of on this journey" if told.any? { |other| namesakes?(other, story) }
    return "its words read out on this journey" if told.any? { |other| same_words?(other, story) }
    return "behind" if candidate.bearing && candidate.bearing.abs > AHEAD && !inside?(candidate)

    telling = Telling.new(story)
    telling.why_not || ("too short to tell on the road (#{telling.text.split.size} words)" if telling.text.split.size < SHORTEST)
  end

  # How long the phone will be speaking, by its recording if it plays one, and the quiet after it.
  def self.quiet_after(text, seconds: nil, now: Time.current) = now + (seconds || text.split.size / WORDS_PER_SECOND).seconds + GAP

  # Metres between two points, on the sphere.
  def self.metres(from_latitude, from_longitude, latitude, longitude)
    radians = ->(degrees) { degrees * Math::PI / 180 }
    a = Math.sin(radians.(latitude - from_latitude) / 2)**2 +
        Math.cos(radians.(from_latitude)) * Math.cos(radians.(latitude)) * Math.sin(radians.(longitude - from_longitude) / 2)**2
    2 * 6_371_008.8 * Math.asin(Math.sqrt(a))
  end

  private

  def nearby
    north, south = @latitude + degrees(REACH + WIDEST), @latitude - degrees(REACH + WIDEST)
    east, west = @longitude + degrees(REACH + WIDEST) / Math.cos(radians(@latitude)), @longitude - degrees(REACH + WIDEST) / Math.cos(radians(@latitude))
    box = "BETWEEN :south AND :north AND %s.longitude BETWEEN :west AND :east"
    Story.published.where("(pins.latitude #{box % 'pins'}) OR (landmarks.outcome = 'found' AND landmarks.latitude #{box % 'landmarks'})",
                          north:, south:, east:, west:).preload(:book, :rating, :stretch, :mending, :pin, :landmark, choice: :place)
  end

  def candidate(story)
    spot = story.spot
    metres = distance(spot.latitude.to_f, spot.longitude.to_f)
    Candidate.new(story:, spot:, metres:, edge: [ metres - spot.radius, 0 ].max, bearing: bearing(spot.latitude.to_f, spot.longitude.to_f), encounter: self)
  end

  def told_stories = @journey&.story_ids || []

  def told
    @told ||= told_stories.empty? ? [] : Story.where(id: told_stories).preload(:pin, :landmark, choice: :place).to_a
  end

  # A story at a landmark is of the landmark; any other, of its Logainm place.
  def place_of(story) = story.spot.is_a?(Landmark) ? [ story.spot.source, story.spot.ref ] : story.choice.logainm_id

  def name_of(story) = TextMatch.words(story.spot.is_a?(Landmark) ? story.spot.name : story.choice.place.name).delete_prefix("the ").presence

  def namesakes?(one, other)
    name_of(one) && name_of(one) == name_of(other) &&
      Encounter.metres(one.spot.latitude.to_f, one.spot.longitude.to_f, other.spot.latitude.to_f, other.spot.longitude.to_f) <= NAMESAKE
  end

  # Two stories of a passage may share sentences: one's end is the other's beginning.
  def same_words?(one, other)
    return false unless one.extraction.passage_id == other.extraction.passage_id

    Telling.new(one).shown_range&.overlap?(Telling.new(other).shown_range || (0...0))
  end

  def inside?(candidate) = candidate.metres <= candidate.spot.radius + @accuracy

  # Where the place is from the traveller: sent, and not said.
  def relation(candidate)
    if inside?(candidate) then "here"
    elsif candidate.bearing&.abs&.<=(45) then "ahead"
    else "nearby"
    end
  end

  def distance(latitude, longitude) = Encounter.metres(@latitude, @longitude, latitude, longitude)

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

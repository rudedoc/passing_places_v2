# Verdicts on where the published stories were put, one line a story in
# db/verdicts.tsv: right, wrong, doubtful, index (not a story) or unknown, judged
# from the passage by the standard in BRIEF (FINDINGS: "Every published story
# checked"). Each keeps the mark it judged (the place, the precision, the
# landmark) and its circle. When a step moves the story the verdict is stale, but
# a right verdict holds when only its circle grew. The steps never read it; the
# map leaves out a story judged wrong or doubtful while it stands where it was
# judged (Story.published), so no known or likely error waits on the map for a
# rule to move it.
class Verdicts
  FILE = Rails.root.join("db/verdicts.tsv")
  HEADER = %w[story_id verdict cause note judge judged_on mark radius].freeze
  KINDS = %w[right wrong doubtful index unknown].freeze
  HELD = %w[wrong doubtful].freeze # off the map while they stand (28 December: doubtful too)
  Row = Data.define(:story_id, :verdict, :cause, :note, :judge, :judged_on, :mark, :radius)

  BRIEF = <<~TEXT.freeze
    Each story below was read from an old Irish book and put on a map. Judge whether it was put in the right place.
    For each story you see the book's own name for the place and its other words, what the gazetteer (Logainm) was
    asked, the place chosen and why, the mark (a circle of a given radius, or a landmark's point), and the passage.

    - right: where the story happened, read from the passage, lies in the circle, or the landmark is the building or
      site the book means. Coarse is right: "in Dublin" at the city's circle; a church in Finglas in Finglas's circle.
    - wrong: a different place of the name (the battle of Aughrim, in Galway, at Aughrim in Wicklow; Whitehall in
      London at a townland in Meath), or the spot clearly outside the circle.
    - doubtful: probably the wrong building, a street or point finer than the book supports, or you cannot be sure
      the spot is inside the circle.
    - index: not a story but an index or list line. unknown: where it happened cannot be told.
    Judge by the passage, not the heading: a heading can be a running head left over from an earlier page. Use the
    passage and your knowledge of Irish places; here 0.01 degrees is about 1.1 km north-south and 0.67 km east-west.

    Write one line per story, tab-separated: id, verdict, cause, note. The cause, for wrong or doubtful (else -), is
    one of: town_elsewhere, abroad_namesake, namesake_in_area, larger_place_misses, wrong_landmark, over_precise,
    wrong_heading, county_as_town, street_estate, not_a_place_story, other. The note: a few words (else -).
  TEXT

  class << self
    attr_writer :file

    def file = @file || FILE

    # The mark a verdict judges, and the circle's radius in metres (0 for a point).
    def mark(story)
      landmark = story.landmark&.found? ? story.landmark.ref : "-"
      [ "#{story.choice.logainm_id}/#{story.pin.precision}/#{landmark}", story.spot.radius ]
    end

    def rows
      return {} unless file.exist?

      file.readlines.drop(1).to_h { |line| row = Row.new(*line.chomp.split("\t", -1)); [ row.story_id.to_i, row ] }
    end

    # The stories judged wrong or doubtful that still stand where they were judged. Kept until
    # the file or a step's output changes: the steps replace their rows, never update them.
    def held_ids
      key = [ file.to_s, file.exist? && file.mtime, Choice.maximum(:id), Pin.maximum(:id), Landmark.maximum(:id) ]
      return @held_ids.last if @held_ids&.first == key

      held = rows.select { |_, row| HELD.include?(row.verdict) }
      ids = held.empty? ? [] : Story.placed.where(id: held.keys).preload(:pin, :landmark, :choice).select { |story| state(story, held[story.id]) == :fresh }.map(&:id)
      (@held_ids = [ key, ids ]).last
    end

    # :fresh, :stale or :unjudged.
    def state(story, row)
      return :unjudged unless row

      mark, radius = mark(story)
      return :stale unless row.mark == mark

      radius == row.radius.to_i || (row.verdict == "right" && radius > row.radius.to_i) ? :fresh : :stale
    end

    # verdicts: { story => [ verdict, cause, note ] }, each kept with the story's mark now.
    def record!(verdicts, judge:, on: Date.current)
      all = rows
      verdicts.each do |story, (verdict, cause, note)|
        raise ArgumentError, "story #{story.id}: “#{verdict}” is not a verdict" unless KINDS.include?(verdict)

        mark, radius = mark(story)
        all[story.id] = Row.new(story.id.to_s, verdict, cause.presence || "-", note.to_s.tr("\t\n", "  ").squish.presence || "-",
                                judge, on.iso8601, mark, radius.to_s)
      end
      file.write([ HEADER, *all.sort.map { |_, row| row.to_h.values } ].map { |values| values.join("\t") }.join("\n") + "\n")
    end

    # What a judge sees of a story: the passage from the nearest name before the
    # quote to just after it (all of a short passage), and whether the book's name
    # is only in the heading.
    def entry(story)
      passage = story.extraction.passage
      text = passage.text.to_s
      choice = story.choice
      place = choice.place
      spot = story.spot
      [ "##{story.id} [#{story.book.slug}] passage #{passage.position}, heading “#{passage.chapter.to_s.squish[0, 60]}”: #{story.title}",
        "  book's name: “#{story.place_name}”#{' (only in the heading)' if heading_only?(story, text)}; other names: " \
        "#{story.other_names.presence&.map { "“#{_1}”" }&.join(', ') || 'none'}; larger place: #{story.within_found ? "“#{story.within}”" : 'none'}; " \
        "words for where: #{story.place_words_found ? "“#{story.place_words.to_s.squish}”" : 'none'}",
        "  Logainm asked: #{story.lookup.queries.map { |query| asked(query) }.join(', ')}",
        "  chosen: #{place.name} (#{[ place.category, place.county && "County #{place.county}" ].compact.join(', ')}) by #{choice.rule}; " \
        "mark: #{spot.is_a?(Landmark) ? "landmark “#{spot.label}” (#{spot.ref}), #{spot.metres} m from the place's point" : "a circle of #{spot.radius} m (#{spot.precision})"} " \
        "at #{spot.latitude.to_f.round(4)}, #{spot.longitude.to_f.round(4)}",
        "  passage: …#{window(story, text)}…", "" ].join("\n")
    end

    private

    def asked(query)
      notes = { "larger" => "the larger place", "around" => "around", "respelt" => "respelt" }.filter_map { |key, label| label if query[key] }
      notes << "today's name for #{query['old_name']}" if query["old_name"]
      "“#{query['query']}”#{" (#{notes.join(', ')})" if notes.any?}=#{query['count']}"
    end

    def heading_only?(story, text) = !TextMatch.words_in?(story.place_name, text) && TextMatch.words_in?(story.place_name, story.extraction.passage.chapter)

    def window(story, text)
      return text.squish if text.size <= 1_500

      quote = TextMatch.quote_range(story.quote, text) or return story.quote.to_s.squish
      names = [ story.place_name, *story.other_names, story.within ].compact_blank
      named = names.filter_map { |name| text[0...quote.begin].rindex(/\b#{Regexp.escape(name)}\b/i) }.max
      from = [ named ? named - 80 : quote.begin - 400, quote.begin - 1_600, 0 ].max
      text[from..[ quote.end + 200, text.size - 1 ].min].squish
    end
  end
end

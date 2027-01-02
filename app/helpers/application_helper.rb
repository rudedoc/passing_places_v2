# Helpers for the public pages, and the header link the admin pages share.
module ApplicationHelper
  # Where a story happened, as closely as its book says.
  WHERE = {
    "site" => "At %s", "street" => "On %s", "townland" => "Somewhere in the townland of %s", "settlement" => "Somewhere in %s", "city" => "Somewhere in %s",
    "feature" => "At or near %s", "parish" => "Somewhere in the parish of %s", "barony" => "Somewhere in the barony of %s"
  }.freeze

  # What the circle around a story's place means.
  CIRCLE = {
    "street" => "the street", "townland" => "the townland", "settlement" => "the town", "city" => "the city", "feature" => "the place",
    "parish" => "the parish", "barony" => "the barony"
  }.freeze

  # A link in a header, marked when it is the page you are on.
  def nav_pill(label, path, active: current_page?(path), size: "text-xs px-2.5 py-1")
    link_to label, path, aria: ({ current: "page" } if active),
                         class: "rounded-full font-medium #{size} #{active ? 'bg-accent-soft text-accent' : 'text-ink-2 hover:bg-card-muted hover:text-ink'}"
  end

  # A choice in the books page's filters: the page with one filter changed and the others kept,
  # marked when it is the choice made.
  def shelf_link(shelf, label, count: nil, **change)
    current = { county: shelf.county, decade: shelf.decade, sort: (shelf.sort unless shelf.sort == "year") }
    active = change.all? { |key, value| current[key] == value }
    text = count ? safe_join([ label, " ", tag.span(count, class: "tabular-nums text-ink-3") ]) : label
    link_to text, books_path(current.merge(change).compact), aria: ({ current: "true" } if active),
                  class: "rounded-full border px-2.5 py-1 text-sm #{active ? 'border-accent bg-accent-soft text-accent' : 'border-hairline text-ink-2 hover:bg-card-muted hover:text-ink'}"
  end

  # "Somewhere in the townland of Mellifont", or "At Trim Castle in Trim" where the book
  # names a landmark that was found ("On Sackville Street in County Dublin" for a street),
  # the place name linked to its page. A landmark and place of one name are named once.
  def where_words(story, link: true)
    place, spot = story.choice.place, story.spot
    name = place.category == "county" ? "County #{place.name}" : PlaceName.plain(place.name)
    before = if spot.is_a?(Landmark)
      on = spot.precision == "street" && !spot.label.match?(/\A\d|chapel\z/i)
      "#{on ? 'On' : 'At'} #{"#{spot.label} in " unless spot.label == PlaceName.the(name)}"
    else
      WHERE.fetch(spot.stand_in? ? PinPlace.precision_for(place) : spot.precision, "At %s").delete_suffix("%s")
    end
    the, name = (before.end_with?(" of ") ? name.sub(/\AThe /, "the ") : PlaceName.the(name)).match(/\A(the )?(.+)\z/).captures
    name = link_to(name, place_path(place.logainm_id), class: "underline decoration-hairline underline-offset-4 hover:text-sign") if link
    safe_join([ before, the, name ].compact)
  end

  # What the mark on the map says about how sure the place is, and whose point it is.
  def mark_note(spot)
    return landmark_note(spot) if spot.is_a?(Landmark)

    pin = spot
    choice = pin.choice
    story = choice.lookup.story
    circle = CIRCLE.fetch(pin.precision, "the place")
    if pin.precision == "site"
      return "The book names the spot, but Logainm gives its point only roughly, so the map shows a small circle." if pin.approximate

      return "The dot marks the spot the book names."
    end
    if pin.stand_in?
      return "The book names #{choice.place.name}, but Logainm's point for it is a stand-in, shared with other places of its #{pin.precision}, " \
             "so the map shows the #{pin.precision}'s circle: it lies somewhere within it."
    end
    far = choice.rule.to_s.split("+").include?("far")
    if choice.lookup.larger_place? || far
      return "The book names “#{story.place_name}”, which Logainm #{far ? 'has only far from here' : 'does not have'}, " \
             "so the map shows #{choice.place.name}, the larger place the book gives: it happened in or near this circle."
    end
    if (landmark = pin.landmark) && landmark.outcome.in?(%w[none several]) && landmark.kind
      found = { "several" => "several are recorded", "none" => landmark.reason.to_s.start_with?("One ") ? "the one recorded may not be it" : "none is recorded" }
      return "The book speaks of #{landmark.kind.start_with?(/[aeiou]/) ? 'an' : 'a'} #{landmark.kind} here, but #{found.fetch(landmark.outcome)}, " \
             "so the map shows #{circle}: it happened somewhere within it."
    end
    "The book places it no closer than #{circle}, so the map shows a circle, not a point: it happened somewhere within it."
  end

  def landmark_note(landmark)
    return "The circle holds #{landmark.label}, which the book names, from end to end. Its stretches are from #{landmark.credit}." if landmark.precision == "street"
    return "The dot marks #{landmark.label}, which the book names. Its point is from #{landmark.credit}." unless landmark.rule == "only_one"

    "The dot marks the only #{landmark.kind} recorded here: the book speaks of #{landmark.label} and does not name it. Its point is from #{landmark.credit}."
  end

  # Where the book puts the story: its own words, the heading over them, or its title.
  def within_note(story)
    passage = story.extraction.passage
    return "It puts the story in #{story.within}." if TextMatch.words_in?(story.within, passage.text)
    return "The heading over the passage puts it in #{story.within}." if TextMatch.words_in?(story.within, passage.chapter)

    "The book's title puts it in #{story.within}."
  end

  # "Townland, County Louth".
  # What a name asked of Logainm was, besides the book's own: today's name for an old one, a
  # respelling, the larger place the book gives, or the book's county.
  def query_note(query)
    return " (today's name: #{query['via']})" if query["old_name"]
    return " (the larger place the book gives, to see how far the places lie from it)" if query["around"]

    [ (" (respelt)" if query["respelt"]), (query["via"] ? " (the book's county: #{query['via']})" : (" (the larger place the book gives)" if query["larger"])) ].join
  end

  def place_line(place) = [ place.category.upcase_first, place.county && "County #{place.county}" ].compact.join(", ")

  def book_line(book) = [ book.author, book.published_year ].compact_blank.join(", ")

  # A long title cut at its first colon or semicolon: "Tours in Ireland", not its subtitle.
  def short_title(book) = book.title.length > 60 ? book.title.sub(/\s*[:;].*\z/m, "").delete_suffix(".") : book.title

  # The passage a story was read from, paragraph by paragraph, the words
  # the page quotes of it marked: [[html, holds_them]]. A scan's line breaks inside a paragraph read as spaces, and a
  # paragraph that starts in lowercase goes on the one before (a page break mid-sentence).
  def passage_paragraphs(telling)
    text, quote = telling.story.passage.text, telling.shown_range
    spans = text.to_enum(:scan, /(?:[^\n]|\n(?!\s*\n))+/).map { Regexp.last_match.offset(0) }.reject { |from, to| text[from...to].blank? }
    spans = spans.each_with_object([]) { |(from, to), joined| joined.any? && text[from...to].lstrip.match?(/\A\p{Ll}/) ? joined.last[1] = to : joined << [ from, to ] }
    spans.map do |from, to|
      marked = quote && ([ quote.begin, from ].max...[ quote.end + 1, to ].min)
      next [ text[from...to], false ] unless marked && marked.begin < marked.end

      [ safe_join([ text[from...marked.begin], tag.mark(text[marked], class: "rounded-sm bg-accent-soft px-0.5 text-ink"), text[marked.end...to] ]), true ]
    end
  end

  # Whether the paragraphs a quote sits in say more than the quote does: three words or more
  # (a correction can join or part a word).
  def says_more?(paragraphs, quote)
    passage, quoted = [ strip_tags(safe_join(paragraphs.map(&:first), " ")), quote ].map { |text| text.split.grep(/[\p{L}\p{N}]/).size }
    passage - quoted >= 3
  end

  # "Passage 50 of 431, The First Excursion": a chapter in capitals is put in title case.
  def passage_line(passage)
    chapter = passage.chapter.to_s.sub(/[\s,.;:]+\z/, "")
    chapter = chapter.titleize if chapter.present? && chapter == chapter.upcase
    [ "Passage #{passage.position} of #{passage.book.passages.count}", chapter.presence ].compact.join(", ")
  end

  # How far a place's mark leaves it open where its stories happened; nothing where it is a dot.
  def doubt_words(spot)
    return if spot.radius.zero?

    { "site" => "near the spot", "street" => "somewhere on the street", "feature" => "at or near the place" }
      .fetch(spot.precision) { "somewhere in #{CIRCLE.fetch(spot.precision, 'the place')}" }
  end

  # The place a story's mark stands for: "Finglas", or "The castle, Trim" for a landmark in one.
  def mark_name(story)
    spot, place = story.spot, story.choice.place.name
    label = spot.label.upcase_first if spot.is_a?(Landmark)
    return label || place if label.nil? || label == place || label.end_with?(", #{place}")

    "#{label}, #{place}"
  end

  # The book's words that placed a story, with the name they stand for where they leave it
  # out: "Placed by “killed at Clonard”", "Placed by “Baltinglass” and “this abbey”".
  def placed_by(story)
    name, words = (story.place_name if story.place_name_found), (story.place_words if story.place_words_found)
    name = nil if name && words.to_s.downcase.include?(name.downcase)
    "Placed by #{[ name, words ].compact_blank.map { |said| "“#{said.truncate(70, separator: ' ')}”" }.to_sentence}"
  end

  # "37 stories, somewhere in the town".
  def mark_line(stories) = [ pluralize(stories.size, "story"), doubt_words(stories.first.spot) ].compact.join(", ")

  # One mark per place, and per landmark in it, [{ lat, lng, metres, html }], for a story's or a place's map.
  def story_marks(stories)
    stories.group_by(&:mark_key).values.map do |here|
      links = here.map { |story| tag.li(link_to(story.title, story_path(story))) }
      html = tag.p(link_to(mark_name(here.first), place_path(here.first.choice.logainm_id)), class: "font-display text-base font-medium") +
             tag.p(mark_line(here), class: "text-xs text-ink-3") + tag.ul(safe_join(links), class: "mt-1 space-y-1")
      mark_point(here).merge(html: html.to_str)
    end
  end

  # The same for a map of many places (crowd_controller.js), which asks for their stories as
  # they are wanted (ToldController): each with its name and its best story's title, and the
  # year that story's book was published, unless the page is of one book.
  def crowd_marks(stories, book: nil)
    years = book ? {} : Book.where(id: stories.map(&:book_id).uniq).pluck(:id, :published_year).to_h
    stories.group_by(&:mark_key).map do |key, here|
      spot, place, best = here.first.spot, here.first.choice.place, here.min_by(&:order_told)
      mark_point(here).merge(key:, stories: here.size, name: mark_name(here.first), county: place.county_name,
                             doubt: doubt_words(spot), title: best.title, year: years[best.book_id]).compact
    end
  end

  def mark_point(stories) = stories.first.spot.then { |spot| { lat: spot.latitude.to_f, lng: spot.longitude.to_f, metres: spot.radius.to_f } }
end

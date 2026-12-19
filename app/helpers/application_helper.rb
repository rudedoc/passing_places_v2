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

  # "Somewhere in the townland of Mellifont", or "At Trim Castle in Trim" where the book
  # names a landmark that was found ("On Sackville Street in County Dublin" for a street),
  # the place name linked to its page.
  def where_words(story, link: true)
    place, spot = story.choice.place, story.spot
    text = place.category == "county" ? "County #{place.name}" : place.name
    name = link ? link_to(text, place_path(place.logainm_id), class: "underline decoration-hairline underline-offset-4 hover:text-sign") : text
    return safe_join([ "#{spot.precision == 'street' ? 'On' : 'At'} #{spot.label} in ", name ]) if spot.is_a?(Landmark)

    before, after = WHERE.fetch(spot.precision, "At %s").split("%s", 2)
    safe_join([ before, name, after ])
  end

  # What the mark on the map says about how sure the place is, and whose point it is.
  def mark_note(spot)
    if spot.is_a?(Landmark)
      return "The circle holds #{spot.label}, which the book names, from end to end. Its stretches are from #{spot.credit}." if spot.precision == "street"

      return "The dot marks #{spot.label}, which the book names. Its point is from #{spot.credit}."
    end

    pin = spot
    if pin.precision == "site"
      return "The book names the spot, but Logainm gives its point only roughly, so the map shows a small circle." if pin.approximate

      return "The dot marks the spot the book names."
    end
    if pin.precision == "city" && PinPlace.precision_of(pin.choice.place&.category) == "street"
      return "The book names the street, but Logainm gives it only its city's point, so the map shows the city's circle: it happened somewhere within it."
    end
    "The book places it no closer than #{CIRCLE.fetch(pin.precision, 'the place')}, so the map shows a circle, not a point: it happened somewhere within it."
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

  # The passage a story was read from, paragraph by paragraph, the quote marked:
  # [[html, holds_the_quote]]. A scan's line breaks inside a paragraph read as spaces, and a
  # paragraph that starts in lowercase goes on the one before (a page break mid-sentence).
  def passage_paragraphs(story)
    text = story.passage.text
    quote = TextMatch.quote_range(story.quote, text)
    spans = text.to_enum(:scan, /(?:[^\n]|\n(?!\s*\n))+/).map { Regexp.last_match.offset(0) }.reject { |from, to| text[from...to].blank? }
    spans = spans.each_with_object([]) { |(from, to), joined| joined.any? && text[from...to].lstrip.match?(/\A\p{Ll}/) ? joined.last[1] = to : joined << [ from, to ] }
    spans.map do |from, to|
      marked = quote && ([ quote.begin, from ].max...[ quote.end + 1, to ].min)
      next [ text[from...to], false ] unless marked && marked.begin < marked.end

      [ safe_join([ text[from...marked.begin], tag.mark(text[marked], class: "rounded-sm bg-accent-soft px-0.5 text-ink"), text[marked.end...to] ]), true ]
    end
  end

  # "Passage 50 of 431, The First Excursion": a chapter in capitals is put in title case.
  def passage_line(passage)
    chapter = passage.chapter.to_s.sub(/[\s,.;:]+\z/, "")
    chapter = chapter.titleize if chapter.present? && chapter == chapter.upcase
    [ "Passage #{passage.position} of #{passage.book.passages.count}", chapter.presence ].compact.join(", ")
  end

  # One mark per place, and per landmark in it, [{ lat, lng, metres, html }], for the public map.
  def story_marks(stories)
    stories.group_by { |story| [ story.choice.logainm_id, story.spot.try(:ref) ] }.map do |_, here|
      spot, place = here.first.spot, here.first.choice.place
      links = here.map { |story| tag.li(link_to(story.title, story_path(story))) }
      title = link_to(spot.is_a?(Landmark) ? "#{spot.label.upcase_first}, #{place.name}" : place.name, place_path(place.logainm_id))
      html = tag.p(title, class: "font-book text-base italic") +
             tag.p(pluralize(here.size, "story"), class: "text-xs text-ink-3") + tag.ul(safe_join(links), class: "mt-1 space-y-1")
      { lat: spot.latitude.to_f, lng: spot.longitude.to_f, metres: spot.radius, html: html.to_str }
    end
  end
end

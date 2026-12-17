# Helpers for the public pages, and the header link the admin pages share.
module ApplicationHelper
  # How far a story may lie from its point, in metres, by its pin's precision.
  # The public map draws a site as a dot and anything vaguer as a circle this
  # wide: the mark is the precision (dark_drive's rule). Logainm's approximate
  # points add 300 m.
  DOUBT = { "site" => 0, "street" => 150, "townland" => 700, "settlement" => 1_200, "feature" => 1_500, "parish" => 3_000, "barony" => 8_000 }.freeze

  # Where a story happened, as closely as its book says.
  WHERE = {
    "site" => "At %s", "street" => "On %s", "townland" => "Somewhere in the townland of %s", "settlement" => "Somewhere in %s",
    "feature" => "At or near %s", "parish" => "Somewhere in the parish of %s", "barony" => "Somewhere in the barony of %s"
  }.freeze

  # What the circle around a story's place means.
  CIRCLE = {
    "street" => "the street", "townland" => "the townland", "settlement" => "the town", "feature" => "the place",
    "parish" => "the parish", "barony" => "the barony"
  }.freeze

  # A link in a header, marked when it is the page you are on.
  def nav_pill(label, path, active: current_page?(path), size: "text-xs px-2.5 py-1")
    link_to label, path, aria: ({ current: "page" } if active),
                         class: "rounded-full font-medium #{size} #{active ? 'bg-accent-soft text-accent' : 'text-ink-2 hover:bg-card-muted hover:text-ink'}"
  end

  # "Somewhere in the townland of Mellifont", the place name linked to its page.
  def where_words(story, link: true)
    place = story.choice.place
    before, after = WHERE.fetch(story.pin.precision, "At %s").split("%s", 2)
    name = link ? link_to(place.name, place_path(place.logainm_id), class: "underline decoration-hairline underline-offset-4 hover:text-sign") : place.name
    safe_join([ before, name, after ])
  end

  # What the mark on the map says about how sure the place is.
  def mark_note(pin)
    if pin.precision == "site"
      return "The book names the spot, but Logainm gives its point only roughly, so the map shows a small circle." if pin.approximate

      return "The dot marks the spot the book names."
    end
    "The book places it no closer than #{CIRCLE.fetch(pin.precision, 'the place')}, so the map shows a circle, not a point: it happened somewhere within it."
  end

  # "Townland, County Louth".
  def place_line(place) = [ place.category.upcase_first, place.county && "County #{place.county}" ].compact.join(", ")

  def book_line(book) = [ book.author, book.published_year ].compact_blank.join(", ")

  # One mark per place, [{ lat, lng, metres, html }], for the public map.
  def story_marks(stories)
    stories.group_by { |story| story.choice.logainm_id }.map do |_, here|
      pin, place = here.first.pin, here.first.choice.place
      links = here.map { |story| tag.li(link_to(story.title, story_path(story))) }
      html = tag.p(link_to(place.name, place_path(place.logainm_id)), class: "font-book text-base italic") +
             tag.p(pluralize(here.size, "story"), class: "text-xs text-ink-3") + tag.ul(safe_join(links), class: "mt-1 space-y-1")
      { lat: pin.latitude.to_f, lng: pin.longitude.to_f, metres: DOUBT.fetch(pin.precision, 1_500) + (pin.approximate ? 300 : 0), html: html.to_str }
    end
  end
end

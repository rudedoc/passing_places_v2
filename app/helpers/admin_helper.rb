# Helpers for the admin pages: the steps' outputs and their workings.
module AdminHelper
  # The pipeline's steps, in order: key, tab name, page, class.
  STEPS = [
    [ :text, "Text", :admin_book_path, "LoadBook or LoadScan" ], [ :measure, "Measure", :measure_admin_book_path, "MeasureBook" ],
    [ :passages, "Passages", :passages_admin_book_path, "SplitBook" ], [ :stories, "Stories", :stories_admin_book_path, "ExtractStories" ],
    [ :lookups, "Lookups", :lookups_admin_book_path, "LookUpPlace" ], [ :choices, "Choices", :choices_admin_book_path, "ChoosePlace" ],
    [ :map, "Map", :pins_map_path, "PinPlace" ], [ :landmarks, "Landmarks", :landmarks_admin_book_path, "FindLandmark" ],
    [ :wikidata, "Wikidata", :wikidata_admin_book_path, "DescribePlace" ]
  ].freeze

  # Step 7's page: the map, showing one book.
  def pins_map_path(book) = admin_map_path(book: book.slug)

  # A pin's colour is its precision, from dark_drive's palette: sign green for a
  # site, its map purple for a street, tourist brown for a townland, map blue for
  # a settlement or city, lough blue for a river or hill, contour ochre for a parish and
  # grey for a barony. Daylight values, since the map tiles are daylight
  # whatever the page is.
  PRECISION_COLOURS = {
    "site" => "#1f6f4f", "street" => "#45228f", "townland" => "#7a4d33", "settlement" => "#1756ae", "city" => "#1756ae",
    "feature" => "#3d6f8e", "parish" => "#b8865a", "barony" => "#918a7d"
  }.freeze

  # The gate's verdict in a word, linked to the book's Measure page.
  def gate_link(book)
    word, colour = if book.read_by_decision? then [ "read by decision", "text-tourist" ]
    elsif book.cleared? then [ "passed", "text-sign" ]
    elsif book.measurement.nil? then [ "not measured", "text-ink-3" ]
    elsif !book.measurement.current? then [ "measure again", "text-rust" ]
    else [ "failed", "text-rust" ]
    end
    link_to word, measure_admin_book_path(book), class: colour
  end

  def step_name(key) = STEPS.find { |step| step.first == key }[1]

  def step_tabs(book, current)
    tag.nav(class: "flex flex-wrap gap-1 border-b border-hairline mb-6") do
      safe_join(STEPS.each_with_index.map do |(key, name, path, step), index|
        active = key == current
        link_to "#{index + 1} #{name}", public_send(path, book), title: step,
                class: "px-3 py-2 text-sm rounded-t #{active ? 'bg-card border border-b-card border-hairline -mb-px font-semibold' : 'text-ink-2 hover:text-ink'}"
      end)
    end
  end

  # ✓ when the model's words are in the book; a warning when they are not.
  def check(found, blank: false)
    return tag.span("—", class: "text-ink-3") if blank
    found ? tag.span("✓", class: "text-sign", title: "found in the book") : tag.span("✗ not in the book", class: "text-rust text-xs font-semibold")
  end

  # Filter links over counts: {"found" => 12, ...}.
  def filter_links(counts, param, current)
    links = [ link_to("all (#{counts.values.sum})", url_for(param => nil), class: current.blank? ? "font-semibold" : "text-sign") ]
    links += counts.sort_by { |_, count| -count }.map do |value, count|
      link_to "#{value} (#{count})", url_for(param => value), class: current == value ? "font-semibold" : "text-sign"
    end
    tag.p(safe_join(links, " · "), class: "text-sm mb-4")
  end

  # The passage with the story's quote marked in ochre and its place name in lough blue.
  def highlight_passage(text, quote: nil, name: nil)
    html = ERB::Util.html_escape(text).to_str
    escaped_quote = ERB::Util.html_escape(quote.to_s).to_str
    html = html.sub(escaped_quote) { "<mark class=\"bg-contour/30\">#{escaped_quote}</mark>" } if quote.present?
    if name.present?
      pattern = /(?<!\p{L})#{Regexp.escape(ERB::Util.html_escape(name).to_str)}(?!\p{L})/i
      html = html.gsub(pattern) { "<mark class=\"bg-lough/25\">#{Regexp.last_match[0]}</mark>" }
    end
    html.html_safe
  end

  def precision_colour(precision) = PRECISION_COLOURS.fetch(precision, "#918a7d")

  # A coloured dot and a count for each precision on a map.
  def precision_legend(precisions)
    keys = precisions.sort_by { |_, count| -count }.map do |precision, count|
      tag.span(class: "inline-flex items-center gap-1 mr-3") do
        tag.span(class: "inline-block w-3 h-3 rounded-full", style: "background: #{precision_colour(precision)}") + "#{precision} (#{count})"
      end
    end
    tag.p(safe_join(keys), class: "text-sm mb-3")
  end

  # One marker per point, however many stories share it: a stack shows as a bigger circle.
  # With with_book, each story names its book, for a map of several books.
  def pin_points(pins, with_book: false)
    pins.select(&:pinned?).group_by { |pin| [ pin.latitude, pin.longitude ] }.map do |(lat, lng), stack|
      place = stack.first.choice.place
      items = stack.map do |pin|
        story = pin.choice.lookup.story
        book = " <span class=\"text-ink-3\">(#{link_to story.book.title.truncate(40), pins_map_path(story.book)})</span>" if with_book
        "<li>#{link_to story.title, admin_story_path(story)}#{book}</li>"
      end
      { lat: lat.to_f, lng: lng.to_f, colour: precision_colour(stack.first.precision), radius: 5 + 2 * Math.sqrt(stack.size),
        html: "<b>#{h place.name}</b> (#{h place.category}, #{stack.first.precision}) — #{stack.size} #{'story'.pluralize(stack.size)}<ul>#{items.join}</ul>" }
    end
  end

  # Every candidate for one story; the chosen one stands out.
  def candidate_points(candidates, chosen_id)
    candidates.select(&:located?).map do |place|
      chosen = place.logainm_id == chosen_id
      { lat: place.latitude.to_f, lng: place.longitude.to_f, colour: chosen ? "#1f6f4f" : "#918a7d", radius: chosen ? 9 : 6,
        html: "#{link_to place.name, admin_place_path(place.logainm_id)} — #{h place.category}, #{h place.county}#{' <b>(chosen)</b>' if chosen}" }
    end
  end

  def usd(amount) = format("$%.4f", amount)
end

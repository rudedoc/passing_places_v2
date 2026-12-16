module ApplicationHelper
  # The pipeline's steps, in order: key, tab name, page, class.
  STEPS = [
    [ :text, "Text", :book_path, "LoadBook or LoadScan" ], [ :measure, "Measure", :measure_book_path, "MeasureBook" ],
    [ :passages, "Passages", :passages_book_path, "SplitBook" ], [ :stories, "Stories", :stories_book_path, "ExtractStories" ],
    [ :lookups, "Lookups", :lookups_book_path, "LookUpPlace" ], [ :choices, "Choices", :choices_book_path, "ChoosePlace" ],
    [ :map, "Map", :pins_map_path, "PinPlace" ], [ :wikidata, "Wikidata", :wikidata_book_path, "DescribePlace" ]
  ].freeze

  # Step 7's page: the map, showing one book.
  def pins_map_path(book) = map_path(book: book.slug)

  PRECISION_COLOURS = {
    "site" => "#b91c1c", "street" => "#db2777", "townland" => "#ea580c", "settlement" => "#2563eb",
    "feature" => "#059669", "parish" => "#7c3aed", "barony" => "#64748b"
  }.freeze

  # The gate's verdict in a word, linked to the book's Measure page.
  def gate_link(book)
    word, colour = if book.read_by_decision? then [ "read by decision", "text-amber-700" ]
    elsif book.cleared? then [ "passed", "text-emerald-700" ]
    elsif book.measurement.nil? then [ "not measured", "text-stone-500" ]
    elsif !book.measurement.current? then [ "measure again", "text-red-700" ]
    else [ "failed", "text-red-700" ]
    end
    link_to word, measure_book_path(book), class: colour
  end

  def step_name(key) = STEPS.find { |step| step.first == key }[1]

  def step_tabs(book, current)
    tag.nav(class: "flex flex-wrap gap-1 border-b border-stone-300 mb-6") do
      safe_join(STEPS.each_with_index.map do |(key, name, path, step), index|
        active = key == current
        link_to "#{index + 1} #{name}", public_send(path, book), title: step,
                class: "px-3 py-2 text-sm rounded-t #{active ? 'bg-white border border-b-white border-stone-300 -mb-px font-semibold' : 'text-stone-600 hover:text-stone-900'}"
      end)
    end
  end

  # ✓ when the model's words are in the book; a warning when they are not.
  def check(found, blank: false)
    return tag.span("—", class: "text-stone-400") if blank
    found ? tag.span("✓", class: "text-emerald-600", title: "found in the book") : tag.span("✗ not in the book", class: "text-red-600 text-xs font-semibold")
  end

  # Filter links over counts: {"found" => 12, ...}.
  def filter_links(counts, param, current)
    links = [ link_to("all (#{counts.values.sum})", url_for(param => nil), class: current.blank? ? "font-semibold" : "text-sky-700") ]
    links += counts.sort_by { |_, count| -count }.map do |value, count|
      link_to "#{value} (#{count})", url_for(param => value), class: current == value ? "font-semibold" : "text-sky-700"
    end
    tag.p(safe_join(links, " · "), class: "text-sm mb-4")
  end

  # The passage with the story's quote marked in amber and its place name in blue.
  def highlight_passage(text, quote: nil, name: nil)
    html = ERB::Util.html_escape(text).to_str
    escaped_quote = ERB::Util.html_escape(quote.to_s).to_str
    html = html.sub(escaped_quote) { "<mark class=\"bg-amber-200\">#{escaped_quote}</mark>" } if quote.present?
    if name.present?
      pattern = /(?<!\p{L})#{Regexp.escape(ERB::Util.html_escape(name).to_str)}(?!\p{L})/i
      html = html.gsub(pattern) { "<mark class=\"bg-sky-200\">#{Regexp.last_match[0]}</mark>" }
    end
    html.html_safe
  end

  def precision_colour(precision) = PRECISION_COLOURS.fetch(precision, "#94a3b8")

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
        book = " <span style=\"color: #78716c\">(#{link_to story.book.title.truncate(40), pins_map_path(story.book)})</span>" if with_book
        "<li>#{link_to story.title, story_path(story)}#{book}</li>"
      end
      { lat: lat.to_f, lng: lng.to_f, colour: precision_colour(stack.first.precision), radius: 5 + 2 * Math.sqrt(stack.size),
        html: "<b>#{h place.name}</b> (#{h place.category}, #{stack.first.precision}) — #{stack.size} #{'story'.pluralize(stack.size)}<ul>#{items.join}</ul>" }
    end
  end

  # Every candidate for one story; the chosen one stands out.
  def candidate_points(candidates, chosen_id)
    candidates.select(&:located?).map do |place|
      chosen = place.logainm_id == chosen_id
      { lat: place.latitude.to_f, lng: place.longitude.to_f, colour: chosen ? "#b91c1c" : "#64748b", radius: chosen ? 9 : 6,
        html: "#{link_to place.name, place_path(place.logainm_id)} — #{h place.category}, #{h place.county}#{' <b>(chosen)</b>' if chosen}" }
    end
  end

  def usd(amount) = format("$%.4f", amount)
end

require "test_helper"

# The public pages show only published stories: on the map, with a quote found
# in the book, from a book cleared for public release.
class PublicPagesTest < ActionDispatch::IntegrationTest
  def pinned_story(book:, **attributes)
    story = create_story(passage: create_passage(book:), place_name: "Muckross", place_name_found: true, summary: "The friars kept a yew tree.", **attributes)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(7, "Muckross"))))
    rate(story)
  end

  test "the books page counts the books the filters leave, by a county they are about and their decade" do
    old = create_book(title: "Old Dublin", counties: [ "Dublin" ], published_year: 1823)
    kerry = create_book(title: "Killarney Legends", counties: [ "Kerry" ], published_year: 1861)
    research = create_book(title: "A Book Still in Copyright", rights_status: "internal_research", counties: [ "Kerry" ], published_year: 1925)
    [ [ old, 8, "Clontarf", "Dublin" ], [ kerry, 7, "Muckross", "Kerry" ], [ kerry, 9, "Ross", "Kerry" ], [ research, 7, "Muckross", "Kerry" ] ].each do |book, id, name, county|
      story = create_story(passage: create_passage(book:), place_name: name, place_name_found: true)
      PinPlace.call(ChoosePlace.call(lookup_with(rate(story), logainm(id, name, county:))))
    end
    page = lambda do |params|
      get books_path(params)
      html = Nokogiri::HTML(response.body)
      { figures: html.css("dl div").map { |tile| tile.text.squish }, books: html.css("ul.divide-y li span.font-display").map(&:text),
        chosen: html.css("nav[aria-label='Filter the books'] a[aria-current]").map { |link| link.text.squish } }
    end

    all = page.({})
    assert_equal [ "Books 2", "Stories on the map 3", "Places 3", "Published 1823–1861" ], all[:figures]
    assert_equal [ "Old Dublin", "Killarney Legends" ], all[:books]
    assert_includes response.body, "has the most stories: 2."
    assert_not_includes response.body, "1920s", "a book in copyright is not counted"

    assert_equal [ "Killarney Legends" ], page.(county: "Kerry")[:books]
    assert_equal [ "Old Dublin" ], page.(decade: 1820)[:books]
    assert_equal [ "Kerry 1", "1860s 1", "Most stories" ], page.(county: "Kerry", decade: 1860, sort: "stories")[:chosen]
    assert_equal [ "Killarney Legends", "Old Dublin" ], page.(sort: "stories")[:books]
    assert_equal all[:books], page.(county: "Nowhere", decade: "x", sort: "bad")[:books], "an unknown filter is no filter"
  end

  test "the front page counts what the map shows, and quotes an example story only while it is published" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ], published_year: 1861)
    story = pinned_story(book:, id: HomeController::EXAMPLES.first[:id], title: "The yew of Muckross", quote: "the friars kept a yew tree")
    pinned_story(book: create_book(title: "Old Kerry", counties: [ "Kerry" ], published_year: 1823), title: "A second tale")

    get root_path
    html = Nokogiri::HTML(response.body)
    assert_includes html.at("h1 + p").text.squish, "2 stories read from 2 out-of-copyright books, county and parish histories, guides and memoirs written between 1823 and 1861."
    assert_equal [ "2", "2", "1", "1" ], html.css("#figures dd").map { |figure| figure.text.strip }, "stories, books, places, counties"
    assert_equal [ "At the spot" ], html.css("#where [role=tab]").map { |tab| tab.text.squish }
    assert_equal "“the friars kept a yew tree”", html.at("#where blockquote").text.strip
    assert_includes html.at("#app").text, "nothing nearby has earned a word", "the phone is quiet when its story is not published"

    story.update!(quote_found: false)
    get root_path
    assert_nil Nokogiri::HTML(response.body).at("#where"), "an example no longer published is left out"
  end

  test "the front page is kept rendered, and made again when a story is no longer published or judged wrong" do
    kept, caching, file = Rails.cache, ActionController::Base.perform_caching, Verdicts.file
    Rails.cache, ActionController::Base.perform_caching = ActiveSupport::Cache::MemoryStore.new, true
    Verdicts.file = Pathname(Dir.mktmpdir).join("verdicts.tsv")
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    pinned_story(book:, title: "The yew of Muckross")
    misquoted, misplaced = pinned_story(book:, title: "A misquoted tale"), pinned_story(book:, title: "A misplaced tale")
    shown = -> { get(root_path) && JSON.parse(Nokogiri::HTML(response.body).at("[data-controller=crowd]")["data-crowd-points-value"]).sole["stories"] }

    assert_equal 3, shown.()
    loaded = []
    ActiveSupport::Notifications.subscribed(->(*, payload) { loaded << payload[:record_count] if payload[:class_name] == "Story" }, "instantiation.active_record") { assert_equal 3, shown.() }
    assert_empty loaded, "the second time no story is loaded"

    misquoted.update!(quote_found: false)
    assert_equal 2, shown.()
    Verdicts.record!({ misplaced => [ "wrong", "other", nil ] }, judge: "test")
    assert_equal 1, shown.()
  ensure
    Rails.cache, ActionController::Base.perform_caching, Verdicts.file = kept, caching, file
  end

  test "the map, a story, its place and its book show only published stories" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    story = pinned_story(book:, title: "The yew of Muckross", quote: "the friars kept a yew tree")
    misquoted = pinned_story(book:, title: "A misquoted tale", quote_found: false)
    research = create_book(title: "A Book Still in Copyright", rights_status: "internal_research", counties: [ "Kerry" ])
    held_back = pinned_story(book: research, title: "A tale held back")
    DescribePlace.call(Place.find_by!(logainm_id: 7), client: FakeWikidata.new(7 => [ wikidata_row("Q1", "Muckross", itemDescription: "townland in County Kerry") ]))

    { root_path => "The yew of Muckross", books_path => "Killarney Legends", book_path(book) => "The yew of Muckross",
      story_path(story) => "The yew of Muckross", place_path(7) => "The yew of Muckross" }.each do |path, shown|
      get path
      assert_response :success, path
      assert_includes response.body, shown, path
      assert_not_includes response.body, "A tale held back", path
      assert_not_includes response.body, "A misquoted tale", path
      assert_not_includes response.body, "Still in Copyright", path
    end

    get story_path(story)
    assert_includes response.body, "Somewhere in the townland of"
    assert_includes response.body, "“Long ago at Muckross the friars kept a yew tree that no one dared to cut.”"
    assert_includes response.body, "Townland in County Kerry."
    story.lookup.update!(queries: [ { "query" => "Muckross", "count" => 1 } ])
    get story_path(story)
    placed = Nokogiri::HTML(response.body).css("section").find { |section| section.text.include?("How it was placed") }.text.squish
    assert_includes placed, "It names the place “Muckross”."
    assert_includes placed, "was asked for “Muckross”: 1 place."
    assert_includes placed, "The place chosen was Muckross (townland, County Kerry), the only place Logainm gave."
    assert_includes placed, "Within 1,000 m of Logainm's point for the townland."

    [ story_path(held_back), story_path(misquoted), book_path(research), place_path(8) ].each do |path|
      get path
      assert_response :not_found, path
    end
  end

  test "a story's page shows the book's whole sentences, the paragraph they are in, and the whole passage" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    text = "The abbey stood by the lake.\n\nLong ago at Muckross the friars kept a yew tree\n\nthat no one dared to cut. So it grew.\n\nThe end."
    passage = create_passage(book:, text:, chapter: "MUCKROSS ABBEY,")
    story = create_story(passage:, title: "The yew of Muckross", quote: "the friars kept a yew tree that no one dared", place_name: "Muckross", place_name_found: true)
    PinPlace.call(ChoosePlace.call(lookup_with(rate(story), logainm(7, "Muckross"))))

    get story_path(story)
    page = Nokogiri::HTML(response.body)
    assert_includes response.body, "Passage 1 of 1, Muckross Abbey"
    excerpt = page.css("section div.font-book").first
    assert_equal "“Long ago at Muckross the friars kept a yew tree that no one dared to cut.”", page.at("blockquote").text
    assert_equal "Long ago at Muckross the friars kept a yew tree\n\nthat no one dared to cut.", excerpt.at("mark").text, "a page break mid-sentence is one paragraph"
    assert_match "So it grew.", excerpt.text
    assert_no_match "The abbey stood", excerpt.text
    assert_match "The abbey stood by the lake.", page.at("details").text

    passage.update!(text: "The abbey stood by the lake.\n\nAt Muckross the friars kept a yew tree that no one dared to cut.t\n\nThe end.")
    get story_path(story)
    page = Nokogiri::HTML(response.body)
    assert_equal "“At Muckross the friars kept a yew tree that no one dared to cut.”", page.at("blockquote").text
    assert_equal 1, page.css("section div.font-book").size, "a paragraph that is only the quote is not shown again"
    assert_match "no one dared to cut.t", page.at("details mark").text, "the passage stays as scanned"
  end

  test "the stretches page shows what is read of each story, and why one has none" do
    story = pinned_story(book: create_book(title: "Killarney Legends", counties: [ "Kerry" ]), title: "The yew of Muckross", quote: "the friars kept a yew tree")
    size = story.passage.text.size
    stretch = Stretch.create!(story:, outcome: "chosen", first_sentence: 1, last_sentence: 1, starts_at: 0, ends_at: size, words: 15, named: true, faults: [ "it opens on a scrap" ], reason: "tells it all", stretch_version: "test")
    get admin_stretches_path(county: "Kerry")
    assert_select "td", /Long ago at Muckross/
    assert_match "Asked again: it opens on a scrap", response.body
    stretch.update!(outcome: "failed", reason: "Not used: it is 300 words long.")
    get admin_stretches_path(outcome: "failed")
    assert_match "Not used: it is 300 words long.", response.body
  end

  test "the recordings page plays each beside its words, and says which the phone no longer plays" do
    story = pinned_story(book: create_book(title: "Killarney Legends", counties: [ "Kerry" ]), title: "The yew of Muckross", quote: "the friars kept a yew tree")
    script = Telling.new(story.reload).text
    recording = Recording.create!(story:, outcome: "recorded", sha: Recording.sha(script), script:, seconds: 30, credits: 90, reason: "x", record_version: "test")
    get admin_recordings_path(county: "Kerry")
    assert_select "audio[src=?]", recording.path
    assert_no_match "Not played", response.body
    recording.update!(sha: "old")
    get admin_recordings_path
    assert_match "Not played", response.body
  end

  test "a story's page shows what the phone says of it on this machine, and never on the server" do
    story = pinned_story(book: create_book(title: "Killarney Legends", counties: [ "Kerry" ]), title: "The yew of Muckross", quote: "the friars kept a yew tree")
    get story_path(story)
    assert_equal Telling.new(story).text, Nokogiri::HTML(response.body).at("#spoken [data-spoken]").text

    Rails.env = "production"
    get story_path(story)
    assert_response :success
    assert_select "#spoken", 0
  ensure
    Rails.env = "test"
  end

  test "a story whose book names a landmark that was found is shown at it, a dot, with whose point it is" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    story = pinned_story(book:, title: "The yew of Muckross", quote: "the friars kept a yew tree", place_words: "in the friary of Muckross", place_words_found: true)
    Monument.create!(source: "smr", ref: "KE071-001----", kind: "Religious house - Franciscan friars", name: "Muckross Friary", latitude: 52.003, longitude: -9.5)
    assert FindLandmark.call(story.pin).found?

    get story_path(story)
    assert_includes response.body, "At Muckross Friary in"
    assert_includes response.body, "The dot marks Muckross Friary, which the book names"
    assert_includes response.body, "Sites and Monuments Record, KE071-001---- (CC BY 4.0)"
    get root_path
    mark = JSON.parse(Nokogiri::HTML(response.body).at("[data-controller=crowd]")["data-crowd-points-value"]).sole
    assert_equal [ 52.003, 0 ], [ mark["lat"], mark["metres"] ]
  end

  test "the maps of many places have each place's number of stories, its best one and how wide its doubt is, and ask for the rest" do
    book = create_book(title: "Killarney Legends", published_year: 1831, counties: [ "Kerry" ])
    pinned_story(book:, title: "The yew of Muckross")
    rate(pinned_story(book:, title: "The bell of Muckross"), 5)
    { root_path => "", book_path(book) => book.slug }.each do |path, slug|
      get path
      map = Nokogiri::HTML(response.body).at("[data-controller=crowd]")
      assert_equal [ told_path, slug ], [ map["data-crowd-url-value"], map["data-crowd-book-value"].to_s ], path
      mark = JSON.parse(map["data-crowd-points-value"]).sole
      assert_equal [ "7", "Muckross", "Kerry", 2, 1000, "somewhere in the townland", "The bell of Muckross" ],
                   mark.values_at("key", "name", "county", "stories", "metres", "doubt", "title"), path
      assert_equal [ (1831 if slug.empty?) ], [ mark["year"] ], "the year is left out where all are of one book"
    end
  end

  test "the stories told beside a map are the published ones of the places asked for, best first, the best three or all, of one book or any" do
    book, other = %w[Killarney\ Legends Old\ Kerry].map { |title| create_book(title:, counties: [ "Kerry" ]) }
    5.times { |n| rate(pinned_story(book:, title: "Tale #{n}"), [ 3, 4, 3, 5, 3 ][n]) }
    pinned_story(book: other, title: "A tale of the other book")
    rate(pinned_story(book:, title: "A dry record"), 2)
    titles = lambda do |params|
      get told_path(params)
      assert_response :success
      Nokogiri::HTML(response.body).css("li .font-display").map(&:text)
    end

    assert_equal [ "Tale 3", "Tale 1", "Tale 0" ], titles.(at: [ "7" ])
    assert_includes response.body, "6 stories, somewhere in the townland"
    assert_includes response.body, "All 6 stories here"
    assert_equal "noindex", response.headers["X-Robots-Tag"]
    assert_equal [ "Tale 3", "Tale 1", "Tale 0", "Tale 2", "Tale 4", "A tale of the other book" ], titles.(at: [ "7" ], whole: 1)
    assert_equal [ "A tale of the other book" ], titles.(at: [ "7" ], book: other.slug)
    assert_empty titles.(at: [ "7~way/30", "8", "x" ]), "no such mark"
    assert_empty titles.({})
  end

  test "each story told beside a map names its book, author and year, and the words and steps that placed it" do
    book = create_book(title: "Killarney Legends: with their Scenery and Traditions, and the Songs of the Lakes", author: "T. Crofton Croker", published_year: 1831, counties: [ "Kerry" ])
    story = rate(pinned_story(book:, title: "The yew of Muckross"), 4)
    get told_path(at: [ "7" ])
    told = Nokogiri::HTML(response.body).at("li")
    assert_equal "Killarney Legends, T. Crofton Croker, 1831", told.at("p").text.squish
    assert_equal [ book_path(book), book.title ], %w[href title].map { |name| told.at("p a")[name] }
    assert_equal "Placed by “#{story.place_name}”", told.at("details summary").text
    assert_includes told.at("details").text.squish, "The place chosen was Muckross"
    assert_nil told.at("a details"), "the steps open without leaving the map"

    get told_path(at: [ "7" ], book: book.slug)
    told = Nokogiri::HTML(response.body).at("li")
    assert_nil told.at("p"), "a book's own page has named it"
    assert told.at("details")
  end

  test "a story Logainm places only in a county is shown, on the map, at the building its book names" do
    book = create_book(title: "The Rising", counties: [ "Dublin" ])
    story = create_story(passage: create_passage(book:), title: "The flag on the Post Office", place_name: "G.P.O.", place_name_found: true)
    pin = PinPlace.call(ChoosePlace.call(lookup_with(rate(story), logainm(9, "Dublin", category: "county", county: nil))))
    OsmFeature.create!(osm_type: "node", osm_id: 1, kind: "heritage", name: "General Post Office", tags: { "heritage" => "4" },
                       county: "Dublin", latitude: 53.3498, longitude: -6.2603)
    assert_not pin.pinned?
    assert FindLandmark.call(pin).found?

    get story_path(story)
    assert_includes response.body, "At the General Post Office in"
    assert_includes response.body, "County Dublin"
    assert_includes response.body, "OpenStreetMap, node/1 (© OpenStreetMap contributors, ODbL)"
    get root_path
    mark = JSON.parse(Nokogiri::HTML(response.body).at("[data-controller=crowd]")["data-crowd-points-value"]).sole
    assert_equal [ 53.3498, 0 ], [ mark["lat"], mark["metres"] ]
  end

  test "how it works counts every step down to the stories the map shows" do
    book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    pinned_story(book:, title: "The yew of Muckross")
    pinned_story(book:, title: "A misquoted tale", quote_found: false)
    pinned_story(book: create_book(title: "A Book Still in Copyright", rights_status: "internal_research", counties: [ "Kerry" ]), title: "A tale held back")
    rate(pinned_story(book:, title: "A confirmation at Muckross"), 2)
    pinned_story(book:, title: "A tale not rated yet").rating.destroy!

    stories = Funnel.new.stories.stages
    assert_equal [ 5, 4, 4, 4, 4, 4, 3, 3, 1 ], stories.map(&:count)
    assert_equal Story.published.count, stories.last.count
    assert_equal({ "quote not found word for word" => 1 }, stories.second.dropped)
    assert_equal({ "from a book still in copyright" => 1 }, stories[6].dropped)
    assert_equal [ 1, 0, 1 ], stories.last.dropped.values, "a dry record, no list line, and one not rated yet"

    get funnel_path
    assert_response :success
    assert_includes response.body, "From the books to the map"
    assert_not_includes response.body, "A tale held back"
  end
end

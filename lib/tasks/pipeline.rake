# The eight steps, run in order. Each task takes an optional book slug, and runs
# every book without one: bin/rails "pipeline:split[killarney]". The slug
# "development" names the books the steps are developed on.
#
# A step's output hangs off its input, so running a step again deletes what the
# later steps made from it. The lookup, choose and pin tasks therefore run the
# steps after them too. Load and split refuse to delete stories without FORCE=1.
# Extraction reads only books that MeasureBook's gate cleared: they passed, or
# config/books.yml records why they are read anyway (read_despite_gate). With
# PASSAGES=20 it reads a sample of 20 passages from each book.
namespace :pipeline do
  # Dublin and Meath books of different kinds: proofread memoir, fact-dense parish
  # history (Ball, the Diocese), topography (Joyce, the Boyne), legend, single
  # sites quoting Latin charters (Mellifont, Butler's Trim), and a city in 1916.
  DEVELOPMENT = %w[police-magistrate county-dublin-6 neighbourhood-of-dublin dublin-in-irish-legend
                   beauties-of-the-boyne diocese-of-meath-1 mellifont-abbey sinn-fein-rebellion butler-trim].freeze

  def books_for(args)
    slugs = args[:slug] == "development" ? DEVELOPMENT : args[:slug]
    return Book.order(:id) unless slugs

    books = Book.where(slug: slugs).order(:id)
    missing = Array(slugs) - books.map(&:slug)
    missing.empty? ? books : abort("no book #{missing.join(', ')}")
  end

  def force? = ENV["FORCE"] == "1"

  # The prose passages step 4 would read: all of them, or with PASSAGES=n, n of
  # them spread evenly through the book (the same n each time), less any read.
  def passages_to_read(book)
    passages = book.passages.prose.includes(:extraction).to_a
    count = ENV["PASSAGES"].to_i
    passages = (0...count).map { |index| passages[((index + 0.5) * passages.size / count).floor] } if count.positive? && passages.size > count
    passages.reject { |passage| passage.extraction&.read? }
  end

  def place_stories(stories, from:)
    stories.includes(:lookup).each do |story|
      lookup = from == :lookup ? LookUpPlace.call(story) : story.lookup
      next unless lookup

      choice = from == :pin ? lookup.choice : ChoosePlace.call(lookup)
      PinPlace.call(choice) if choice
    end
  end

  desc "Step 1: prepare each book's text: LoadBook for Gutenberg, LoadScan for Internet Archive scans"
  task :load, [ :slug ] => :environment do |_, args|
    loaders = { LoadBook::PROVIDER => LoadBook, LoadScan::PROVIDER => LoadScan }
    books_for(args).each do |book|
      loaders.fetch(book.provider).call(book, force: force?)
      puts "#{book.slug}: #{book.text.length} characters (#{book.load_version})"
    end
  end

  desc "Step 2: measure each book's text; the gate decides whether it may be read for stories"
  task :measure, [ :slug ] => :environment do |_, args|
    books_for(args).each do |book|
      measurement = MeasureBook.call(book)
      puts "#{book.slug}: #{measurement.passed? ? 'passed' : "FAILED #{measurement.failures.join('; ')}"}"
    end
  end

  desc "Step 3: cut each book into passages"
  task :split, [ :slug ] => :environment do |_, args|
    books_for(args).each do |book|
      passages = SplitBook.call(book, force: force?)
      puts "#{book.slug}: #{passages.size} passages (#{passages.count { |passage| passage.kind == 'list' }} lists)"
    end
  end

  desc "Estimate what step 4 would cost, without calling the model"
  task :price, [ :slug ] => :environment do |_, args|
    total = [ 0, 0 ]
    books_for(args).each do |book|
      unless book.cleared?
        puts format("%-32s not cleared: %s", book.slug, book.gate)
        next
      end

      unread = passages_to_read(book)
      input = unread.sum { |passage| (ExtractStories::SYSTEM.length + passage.text.length + 300) / 4.3 }
      # Output per passage, reasoning included: 1,666 tokens on average over 60 passages
      # of three Dublin books (13 December), 1,544 to 1,768 by book; 10% of passages
      # took over 3,757.
      low, high = [ 1_500, 2_500 ].map { |output| (input * OpenRouter::PRICES[:input] + unread.size * output * OpenRouter::PRICES[:output]) / 1_000_000 * 1.1 }
      total = [ total[0] + low, total[1] + high ]
      puts format("%-32s %4d passages to read  $%.2f to $%.2f", book.slug, unread.size, low, high)
    end
    puts format("%-32s %24s  $%.2f to $%.2f   (#{OpenRouter::MODEL})", "total", "", *total)
  end

  desc "Step 4: read each passage for stories (spends money: needs SPEND=yes)"
  task :extract, [ :slug ] => :environment do |_, args|
    abort "Step 4 calls #{OpenRouter::MODEL} and costs money. Check bin/rails pipeline:price, then run with SPEND=yes." unless ENV["SPEND"] == "yes"

    books_for(args).each do |book|
      unless book.cleared?
        puts "#{book.slug}: skipped, #{book.gate}. To read it anyway, record why under read_despite_gate in config/books.yml."
        next
      end

      passages_to_read(book).each do |passage|
        extraction = ExtractStories.call(passage)
        puts "#{book.slug} #{passage.label}: #{extraction.read? ? "#{extraction.stories.size} stories" : "FAILED #{extraction.error}"}"
      end
    end
    puts "spent today: $#{LlmCall.spent_today_usd.round(2)}"
  end

  desc "Delete what step 4 and the steps after it made, hand-check answers too, so step 4 reads again (FORCE=1)"
  task :clear, [ :slug ] => :environment do |_, args|
    abort "This deletes stories, their places and the hand-check answers on them. Run with FORCE=1." unless force?

    books_for(args).each do |book|
      count = Extraction.joins(:passage).where(passages: { book_id: book.id }).delete_all
      puts "#{book.slug}: the stories of #{count} passages deleted" if count.positive?
    end
  end

  desc "Step 4 again, without the model: check every story against the book, from the saved answers"
  task :recheck, [ :slug ] => :environment do |_, args|
    books_for(args).each do |book|
      extractions = book.extractions.where(status: "read").includes(:llm_call, :stories, passage: :book)
      extractions.each { |extraction| ExtractStories.recheck(extraction) }
      puts "#{book.slug}: #{extractions.size} passages checked again, #{book.stories.where(quote_found: false).count} quotes not found"
    end
  end

  desc "Steps 5–7: look up, choose and pin every story"
  task :lookup, [ :slug ] => :environment do |_, args|
    books_for(args).each { |book| place_stories(book.stories, from: :lookup); puts "#{book.slug}: #{book.stories.count} stories placed" }
  end

  desc "Steps 6–7: choose and pin every story again (no Logainm calls)"
  task :choose, [ :slug ] => :environment do |_, args|
    books_for(args).each { |book| place_stories(book.stories, from: :choose); puts "#{book.slug}: chosen again" }
  end

  desc "Step 7: pin every story again"
  task :pin, [ :slug ] => :environment do |_, args|
    books_for(args).each { |book| place_stories(book.stories, from: :pin); puts "#{book.slug}: pinned again" }
  end

  desc "Step 8: describe every chosen place from Wikidata, by its Logainm id (context, not evidence)"
  task :describe, [ :slug ] => :environment do |_, args|
    ids = Choice.where.not(logainm_id: nil).joins(lookup: :story).where(stories: { book_id: books_for(args).map(&:id) }).distinct.pluck(:logainm_id)
    client = Wikidata.new
    Place.where(logainm_id: ids).order(:logainm_id).each { |place| DescribePlace.call(place, client:) }
    puts "#{ids.size} places: #{WikidataEntry.where(logainm_id: ids).group(:status).count.map { |status, count| "#{status} #{count}" }.join(', ')}"
  end
end

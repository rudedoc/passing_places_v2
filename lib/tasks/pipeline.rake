# The seven steps, run in order. Each task takes an optional book slug, and runs
# every book without one: bin/rails "pipeline:split[killarney]".
#
# A step's output hangs off its input, so running a step again deletes what the
# later steps made from it. The lookup, choose and pin tasks therefore run the
# steps after them too. Load and split refuse to delete stories without FORCE=1.
# Extraction reads only books that MeasureBook's gate cleared: they passed, or
# config/books.yml records why they are read anyway (read_despite_gate).
namespace :pipeline do
  def books_for(args)
    args[:slug] ? Book.where(slug: args[:slug]).presence || abort("no book #{args[:slug]}") : Book.order(:id)
  end

  def force? = ENV["FORCE"] == "1"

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

      unread = book.passages.prose.left_joins(:extraction).where("extractions.id IS NULL OR extractions.status = 'failed'")
      input = unread.sum { |passage| (ExtractStories::SYSTEM.length + passage.text.length + 300) / 4.3 }
      low, high = [ 2_500, 4_500 ].map { |output| (input * OpenRouter::PRICES[:input] + unread.size * output * OpenRouter::PRICES[:output]) / 1_000_000 * 1.1 }
      total = [ total[0] + low, total[1] + high ]
      puts format("%-32s %4d passages to read  $%.2f to $%.2f", book.slug, unread.size, low, high)
    end
    puts format("%-32s %24s  $%.2f to $%.2f   (#{OpenRouter::MODEL})", "total", "", *total)
  end

  desc "Step 4: read each passage for stories (spends money: needs SPEND=yes)"
  task :extract, [ :slug ] => :environment do |_, args|
    abort "Step 3 calls #{OpenRouter::MODEL} and costs money. Check bin/rails pipeline:price, then run with SPEND=yes." unless ENV["SPEND"] == "yes"

    books_for(args).each do |book|
      unless book.cleared?
        puts "#{book.slug}: skipped, #{book.gate}. To read it anyway, record why under read_despite_gate in config/books.yml."
        next
      end

      book.passages.prose.includes(:extraction).each do |passage|
        next if passage.extraction&.read?

        extraction = ExtractStories.call(passage)
        puts "#{book.slug} #{passage.label}: #{extraction.read? ? "#{extraction.stories.size} stories" : "FAILED #{extraction.error}"}"
      end
    end
    puts "spent today: $#{LlmCall.spent_today_usd.round(2)}"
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
end

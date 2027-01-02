# The thirteen steps, run in order but for step 12, which goes before 10 and 11. Each task takes an optional book slug, and runs
# every book without one: bin/rails "pipeline:split[butler-trim]".
#
# A step's output hangs off its input, so running a step again deletes what the
# later steps made from it. The lookup and choose tasks therefore run the
# steps after them too. Load and split refuse to delete stories without FORCE=1.
# Extraction reads only books that MeasureBook's gate cleared: they passed, or
# config/books.yml records why they are read anyway (read_despite_gate). With
# PASSAGES=20 it reads a sample of 20 passages from each book.
namespace :pipeline do
  def books_for(args)
    return Book.order(:id) unless args[:slug]

    Book.where(slug: args[:slug]).order(:id).presence || abort("no book #{args[:slug]}")
  end

  def force? = ENV["FORCE"] == "1"

  # The prose passages step 4 would read: all of them, or with PASSAGES=n, n of
  # them spread evenly through the book (the same n each time), less any read and
  # any index (Passage#index?).
  def passages_to_read(book)
    passages = book.passages.prose.includes(:extraction).to_a.reject(&:index?)
    count = ENV["PASSAGES"].to_i
    passages = (0...count).map { |index| passages[((index + 0.5) * passages.size / count).floor] } if count.positive? && passages.size > count
    passages.reject { |passage| passage.extraction&.read? }
  end

  def place_stories(stories, from:)
    stories.includes(:lookup).each do |story|
      lookup = from == :lookup ? LookUpPlace.call(story) : story.lookup
      FindLandmark.call(PinPlace.call(ChoosePlace.call(lookup))) if lookup
    end
  end

  # With COUNTY=Meath, those of the stories at a place in the county.
  def in_county(stories) = stories.select { |story| ENV["COUNTY"].nil? || story.choice.place.county_name.to_s.casecmp?(ENV["COUNTY"]) }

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

  desc "Delete what step 4 and the steps after it made, so step 4 reads again (FORCE=1)"
  task :clear, [ :slug ] => :environment do |_, args|
    abort "This deletes stories and their places. Run with FORCE=1." unless force?

    books_for(args).each do |book|
      count = Extraction.joins(:passage).where(passages: { book_id: book.id }).delete_all
      puts "#{book.slug}: the stories of #{count} passages deleted" if count.positive?
    end
  end

  desc "Steps 5–8: look up, choose, pin every story and find the landmark its book names"
  task :lookup, [ :slug ] => :environment do |_, args|
    books_for(args).each { |book| place_stories(book.stories, from: :lookup); puts "#{book.slug}: #{book.stories.count} stories placed" }
  end

  desc "Steps 6–8: choose, pin and find landmarks again (no Logainm calls)"
  task :choose, [ :slug ] => :environment do |_, args|
    books_for(args).each { |book| place_stories(book.stories, from: :choose); puts "#{book.slug}: chosen again" }
  end

  desc "Step 8: find again the landmark each pinned story's book names (local tables only)"
  task :landmarks, [ :slug ] => :environment do |_, args|
    pins = Pin.joins(choice: { lookup: :story }).where(stories: { book_id: books_for(args).map(&:id) }).includes(choice: [ :place, { lookup: :story } ])
    pins.each { |pin| FindLandmark.call(pin) }
    puts "#{pins.size} pins: " + Landmark.where(pin: pins).group(:outcome).count.map { |outcome, count| "#{outcome} #{count}" }.join(", ")
  end

  desc "Step 9: describe every chosen place from Wikidata, by its Logainm id (context, not evidence)"
  task :describe, [ :slug ] => :environment do |_, args|
    ids = Choice.where.not(logainm_id: nil).joins(lookup: :story).where(stories: { book_id: books_for(args).map(&:id) }).distinct.pluck(:logainm_id)
    client = Wikidata.new
    Place.where(logainm_id: ids).order(:logainm_id).each { |place| DescribePlace.call(place, client:) }
    puts "#{ids.size} places: #{WikidataEntry.where(logainm_id: ids).group(:status).count.map { |status, count| "#{status} #{count}" }.join(', ')}"
  end

  # The stories step 10 rates, before the map shows them (Story.trusted): all of them, or with SAMPLE=n, n of those the phone
  # can say, drawn at random (SEED=1 unless given), the same n each time.
  def stories_to_rate(args)
    stories = in_county(Story.trusted.where(book_id: books_for(args).select(:id)).preload(:passage, :book, :stretch, :mending, choice: :place).order(:id))
    count = ENV["SAMPLE"].to_i
    return stories unless count.positive?

    stories.select { |story| Telling.new(story).why_unfit.nil? }.shuffle(random: Random.new(ENV.fetch("SEED", "1").to_i)).first(count)
  end

  desc "Estimate what step 10 would cost, without calling the model (SAMPLE=n for a sample)"
  task :rate_price, [ :slug ] => :environment do |_, args|
    stories = stories_to_rate(args)
    wanted = RateStories.wanted(stories) # bands still to ask for, three a story less those it has
    tellings = stories.map { |story| Telling.new(story) }.select { |telling| telling.why_unfit.nil? }
    calls = (wanted / RateStories::BATCH.to_f).ceil + (wanted.positive? ? RateStories::TIMES - 1 : 0)
    input = (wanted * tellings.sum { |telling| RateStories.entry(telling).length } / [ tellings.size, 1 ].max + calls * RateStories::SYSTEM.length) / 4.3
    # Output per call of 40, thinking included: 1,103 to 3,536 tokens over the first 13 calls
    # (25 December), most under 1,500.
    low, high = [ 1_100, 3_600 ].map { |output| (input * OpenRouter::PRICES[:input] + calls * output * OpenRouter::PRICES[:output]) / 1_000_000 * 1.1 }
    puts format("%d bands to ask for in about %d calls  $%.2f to $%.2f   (#{OpenRouter::MODEL})", wanted, calls, low, high)
  end

  desc "Step 10: rate how worth telling each story the phone can say is; a thin one stays off the map (spends money: needs SPEND=yes)"
  task :rate, [ :slug ] => :environment do |_, args|
    abort "Step 10 calls #{OpenRouter::MODEL} and costs money. Check bin/rails pipeline:rate_price, then run with SPEND=yes." unless ENV["SPEND"] == "yes"

    ratings = RateStories.call(stories_to_rate(args))
    puts ratings.group(:outcome, :band).count.sort_by { |(outcome, band), _| [ outcome, -band.to_i ] }
                .map { |(outcome, band), count| "#{band ? "#{band} #{Rating::BANDS[band]}" : outcome} #{count}" }.join(", ")
    puts "on the map: #{ratings.merge(Rating.on_the_map).count} of #{ratings.count}"
    puts "spent today: $#{LlmCall.spent_today_usd.round(2)}"
  end

  # Every story step 10 reads, or with SAMPLE=n, n drawn at random (SEED, default 1) of those
  # short enough to say.
  def stories_to_mend(args)
    stories = in_county(Story.trusted.where(book_id: books_for(args).select(:id)).preload(:passage, :stretch, choice: :place).order(:id))
    count = ENV["SAMPLE"].to_i
    return stories unless count.positive?

    stories.select { |story| Telling.new(story, mended: false).fits? }.shuffle(random: Random.new(ENV.fetch("SEED", "1").to_i)).first(count)
  end

  desc "Estimate what step 11 would cost, without calling the model (SAMPLE=n for a sample)"
  task :mend_price, [ :slug ] => :environment do |_, args|
    tellings = MendStories.unread(stories_to_mend(args)).select(&:fits?)
    calls = MendStories.batches(tellings).size
    input = (tellings.sum { |telling| MendStories.entry(telling).length } + calls * (MendStories::SYSTEM.length + 1_200)) / 4.3
    # Output per call of 20: about 25 tokens a story, and the thinking, which varies most: on the
    # sample's calls (25 December) 4,465 tokens on average under mend-v1, 1,119 under mend-v2
    # (half its calls 8 to 13); priced at 1,000 to 4,500 on average.
    low, high = [ 1_000, 4_500 ].map { |think| (input * OpenRouter::PRICES[:input] + calls * (think + MendStories::BATCH * 25) * OpenRouter::PRICES[:output]) / 1_000_000 * 1.1 }
    puts format("%d stories to read in %d calls  $%.2f to $%.2f   (#{OpenRouter::MODEL})", tellings.size, calls, low, high)
  end

  desc "Step 11's checks again, at its current version, on the model's answers from the last reading: no call, no cost"
  task :mend_recheck, [ :slug ] => :environment do |_, args|
    stale = Mending.where(story: Story.where(book_id: books_for(args).select(:id))).where.not(mend_version: MendStories::VERSION)
    before = stale.where(outcome: "mended").sum { |mending| mending.made.size }
    mendings = MendStories.recheck(stale.includes(:llm_call, story: %i[passage book]).to_a)
    made = Mending.where(id: mendings).where(outcome: "mended").sum { |mending| mending.made.size }
    puts "#{mendings.size} checked again: corrections made #{before} → #{made}; still a word unknown: #{Mending.where(id: mendings).unsure.count}"
  end

  desc "Step 11: correct the scanner's misreadings in what the phone would say (spends money: needs SPEND=yes)"
  task :mend, [ :slug ] => :environment do |_, args|
    abort "Step 11 calls #{OpenRouter::MODEL} and costs money. Check bin/rails pipeline:mend_price, then run with SPEND=yes." unless ENV["SPEND"] == "yes"

    mendings = MendStories.call(stories_to_mend(args))
    made = mendings.where(outcome: "mended").sum { |mending| mending.made.size }
    puts mendings.group(:outcome).count.map { |outcome, count| "#{outcome} #{count}" }.join(", ") + "; #{made} corrections made"
    puts "still a word unknown: #{mendings.unsure.count}"
    puts "spent today: $#{LlmCall.spent_today_usd.round(2)}"
  end

  # The stories on the map whose stretch step 12 is to choose.
  def stories_to_stretch(args)
    in_county(Story.published.where(book_id: books_for(args).select(:id)).preload(:book, :stretch, extraction: %i[passage stories], choice: :place).order(:id))
  end

  desc "Estimate what step 12 would cost, without calling the model (COUNTY=Meath)"
  task :stretch_price, [ :slug ] => :environment do |_, args|
    wanted = ChooseStretch.wanted(stories_to_stretch(args))
    passages = wanted.group_by { |story| story.extraction.passage_id }.size
    # Meath's 472 passages cost $0.0074 to $0.0089 each, those asked again included (2 January 2027):
    # the model thinks for 2,300 tokens a call, and longer the more stories a passage holds.
    puts format("%d stories in %d passages  $%.2f to $%.2f   (#{OpenRouter::MODEL})", wanted.size, passages, passages * 0.0070, passages * 0.0090)
  end

  desc "Step 12, before 10 and 11: choose the sentences that tell each story whole (spends money: needs SPEND=yes; COUNTY=Meath)"
  task :stretch, [ :slug ] => :environment do |_, args|
    abort "Step 12 calls #{OpenRouter::MODEL} and costs money. Check bin/rails pipeline:stretch_price, then run with SPEND=yes." unless ENV["SPEND"] == "yes"

    stretches = ChooseStretch.call(stories_to_stretch(args))
    puts stretches.group(:outcome).count.map { |outcome, count| "#{outcome} #{count}" }.join(", ")
    puts "spent today: $#{LlmCall.spent_today_usd.round(2)}"
  end

  # The published stories step 13 records, the most worth telling first: all of them, or with
  # COUNTY=Meath a county's, or with FIRST=n the first n.
  def stories_to_record(args)
    stories = Story.published.where(book_id: books_for(args).select(:id))
                   .preload(:book, :rating, :stretch, :mending, :recording, :pin, :landmark, extraction: :passage, choice: :place)
    stories = in_county(stories)
    abort "no published stories#{" in #{ENV["COUNTY"]}" if ENV["COUNTY"]}" if stories.empty?
    stories.sort_by { |story| [ -(story.rating&.band || 0), story.id ] }.first(ENV["FIRST"]&.to_i || stories.size)
  end

  desc "Estimate what step 13 would cost, without calling the voice (COUNTY=Meath, FIRST=n)"
  task :record_price, [ :slug ] => :environment do |_, args|
    stories = stories_to_record(args)
    characters = RecordStories.wanted(stories).sum(&:length)
    credits = characters * ElevenLabs::CREDITS_A_CHARACTER
    puts format("%d stories, %d readings to pay for, %d characters: about %d credits, $%.2f on the Pro plan   (ElevenLabs %s, %s)",
                stories.size, RecordStories.wanted(stories).size, characters, credits, credits / 1000 * ElevenLabs::USD_A_THOUSAND, ElevenLabs::MODEL, ElevenLabs::VOICE[:name])
  end

  desc "Step 13: have the voice read what the phone says (spends credits: needs SPEND=yes; COUNTY=Meath, FIRST=n)"
  task :record, [ :slug ] => :environment do |_, args|
    abort "Step 13 calls ElevenLabs and spends credits. Check bin/rails pipeline:record_price, then run with SPEND=yes." unless ENV["SPEND"] == "yes"

    recordings = RecordStories.call(stories_to_record(args))
    puts recordings.group(:outcome).count.map { |outcome, count| "#{outcome} #{count}" }.join(", ")
    puts "#{recordings.sum(:credits)} credits paid for these, #{(recordings.sum(:seconds) / 60).round} minutes"
  end
end

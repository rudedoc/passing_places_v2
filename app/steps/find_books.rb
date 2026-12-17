# Step 0. Finds books about a target (a county, or a smaller place within one:
# config/targets.yml) in the Internet Archive's catalogue and Project
# Gutenberg's, ranks every hit by its catalogue record, and shortlists the best
# whose text can be downloaded. Nothing is downloaded or read here.
#
# A record is a few words, so its score only orders the list: whether a book is
# worth having is measured later, by what a sample of it yields. A book's
# place-name density did not predict that (FINDINGS, 17 December). Every hit is
# saved: shortlisted, ranked below the shortlist, or turned away, and why.
class FindBooks
  VERSION = "find-v1"
  SHORTLIST = 25
  MIN_BYTES = 40_000 # about ten passages: less is an article or a pamphlet
  THROUGH = 1930
  PER_QUERY = 10
  ENOUGH = 3 # the target named, and one more sign
  GOOD = /\b(?:histor|antiquit|ancient|annals|survey|topograph|parish|dioces|abbey|monaster|castle|legend|folk|tales|traditions|tour|rambles|excursion|guide|sketches|memorials|recollections|memoir|diar|saint|ruins|round tower|names of places)\w*/i
  BAD = /\b(?:reports?|returns?|bills?|acts?|statutes?|minutes|evidence|commissions?|commissioners|accounts|catalogues?|directory|directories|almanacs?|census|valuations?|index|schemes?|programmes?|sermons?|discourses?|poems?|poetry|verses|a tale|a novel|a romance|magazines?|medical|regulations|correspondence|taxation|poor law|souvenir|a tragedy|a comedy|plays?|drama|charges? delivered|pastoral address)\b/i

  def self.call(target, archive: InternetArchive.new, gutenberg: Gutenberg.new, shortlist: SHORTLIST) = new(target, archive, gutenberg, shortlist).call

  def initialize(target, archive, gutenberg, shortlist)
    @target = target
    @archive = archive
    @gutenberg = gutenberg
    @size = shortlist
    @ours = Book.pluck(:provider, :provider_id, :slug).to_h { |provider, id, slug| [ [ provider, id ], slug ] }
    @copies = Book.pluck(:title, :slug).to_h { |title, slug| [ copy_key(title:), slug ] }
  end

  def call
    hits = (archive_hits + gutenberg_hits).group_by { |hit| [ hit[:provider], hit[:identifier] ] }.map do |_, same|
      same.first.merge(found_by: same.flat_map { |hit| hit[:found_by] }.uniq)
    end
    ranked = hits.map { |hit| scored(hit) }.sort_by { |hit| [ -hit[:score], -hit[:downloads].to_i, hit[:identifier] ] }
    rows = shortlist(ranked)
    Candidate.transaction do
      Candidate.where(target: @target.key).delete_all
      Candidate.insert_all!(rows) if rows.any?
    end
    Candidate.where(target: @target.key).order(:rank)
  end

  private

  def name = @target.name

  # The name in titles and subjects, guarded: it must also say where. Towns in
  # titles, guarded by Ireland. Terms in titles, unguarded.
  def queries
    filters = "AND mediatype:texts AND language:(english OR eng) AND date:[1700-01-01 TO #{THROUGH}-12-31]"
    guard = "(#{any(guard_words)})"
    [ [ "name", "(title:(#{any([ name ])}) OR subject:(#{any([ name ])})) AND (title:#{guard} OR subject:#{guard}) #{filters}" ],
      *@target.towns.each_slice(PER_QUERY).map { |towns| [ "towns", "title:(#{any(towns)}) AND (title:(Ireland OR Irish) OR subject:(Ireland OR Irish)) #{filters}" ] },
      *@target.terms.each_slice(PER_QUERY).map { |terms| [ "terms", "title:(#{any(terms)}) #{filters}" ] } ]
  end

  def guard_words
    @target.place? ? [ @target.county, "Ireland", "Irish" ] : [ "Ireland", "Irish", "County #{name}", "Co. #{name}", "County of #{name}" ]
  end

  def any(names) = names.map { |name| %("#{name}") }.join(" OR ")

  def archive_hits
    queries.flat_map do |label, query|
      @archive.search(query).map do |hit|
        hit.merge(provider: "internet_archive", found_by: [ label ], source_url: "https://archive.org/details/#{hit[:identifier]}")
      end
    end
  end

  # The same three searches, over Gutenberg's catalogue.
  def gutenberg_hits
    named, guard, towns, terms, ireland = [ [ name ], guard_words, @target.towns, @target.terms, %w[Ireland Irish] ].map { |names| pattern(names) }
    @gutenberg.records.filter_map do |record|
      about = "#{record[:title]} | #{record[:subjects].join('; ')}"
      where = "#{about} | #{record[:shelves]}"
      found_by = []
      found_by << "name" if about.match?(named) && where.match?(guard)
      found_by << "towns" if record[:title].match?(towns) && where.match?(ireland)
      found_by << "terms" if record[:title].match?(terms)
      next if found_by.empty?

      id = record[:identifier]
      record.except(:shelves).merge(provider: "gutenberg", found_by:, text_url: "https://www.gutenberg.org/cache/epub/#{id}/pg#{id}.txt",
                                    source_url: "https://www.gutenberg.org/ebooks/#{id}")
    end
  end

  def pattern(names)
    (@patterns ||= {})[names] ||= names.empty? ? /(?!)/ : /(?<!\p{L})(?:#{names.map { |name| Regexp.escape(name) }.join('|')})(?!\p{L})/i
  end

  # Points from the record alone: where the title or subjects name the target,
  # and what the title says the book is.
  def scored(hit)
    title = hit[:title].to_s
    reasons = []
    place = @target.names.find { |candidate| title.match?(pattern([ candidate ])) }
    reasons << [ "title names #{place}", place == name ? 3 : 2 ] if place
    reasons << [ "subjects name it", 1 ] if hit[:subjects].join("; ").match?(pattern(@target.names))
    reasons << [ "“#{title[GOOD].downcase}” in the title", 1 ] if title.match?(GOOD)
    reasons << [ "“#{title[BAD].downcase}” in the title", -5 ] if title.match?(BAD)
    hit.merge(score: reasons.sum(&:last), score_reasons: reasons.map { |text, points| format("%s %+d", text, points) })
  end

  # Down the ranking until the shortlist is full: the rest are not checked.
  def shortlist(ranked)
    kept = {}
    ranked.each_with_index.map do |hit, index|
      outcome, reason, found = judge(hit, kept)
      kept[copy_key(hit)] = hit[:identifier] if outcome == "shortlisted"
      reason = "Rank #{index + 1} of #{ranked.size}. #{reason}"
      row(hit.merge(found.to_h), rank: index + 1, outcome:, reason:)
    end
  end

  def judge(hit, kept)
    return [ "turned_away", "Already a book: #{@ours[[ hit[:provider], hit[:identifier] ]]}." ] if @ours.key?([ hit[:provider], hit[:identifier] ])
    return [ "turned_away", "Another copy of a book we have: #{@copies[copy_key(hit)]}." ] if @copies.key?(copy_key(hit))
    return [ "ranked", "Below the shortlist of #{@size}: its record was not checked." ] if kept.size >= @size
    return [ "turned_away", "Its record scores #{hit[:score]}: a shortlisted book needs #{ENOUGH}." ] if hit[:score] < ENOUGH
    return [ "turned_away", "Another copy of the same volume ranks higher: #{kept[copy_key(hit)]}." ] if kept.key?(copy_key(hit))
    return [ "shortlisted", "Shortlisted: its text is in Gutenberg." ] if hit[:provider] == "gutenberg"

    checked(@archive.item(hit[:identifier]))
  rescue InternetArchive::Error => error
    [ "failed", "Its record could not be checked: #{error.message}" ]
  end

  def checked(item)
    return [ "turned_away", "The Internet Archive has no such item." ] unless item
    return [ "turned_away", "A lending copy: its text cannot be downloaded." ] if item[:restricted]
    return [ "turned_away", "No text file: the scan was not read by OCR." ] unless item[:text_url]

    found = item.slice(:text_url, :text_bytes)
    kb = item[:text_bytes] / 1000
    return [ "turned_away", "#{kb} KB of text, under #{MIN_BYTES / 1000} KB: an article or a pamphlet.", found ] if item[:text_bytes] < MIN_BYTES

    [ "shortlisted", "Shortlisted: #{kb} KB of text.", found ]
  end

  # Two copies of one volume share a key: the main title (before any colon),
  # without volume words or [microform], and the volume. Not the author, whose
  # name each catalogue writes its own way, nor the subtitle, which they shorten.
  def copy_key(hit)
    volume = /\b(?:vol(?:ume)?\.?|v\.|part|book)\s*([ivxlc\d]+)\b/i
    main = hit[:title].to_s.gsub(/\[[^\]]*\]/, "").split(/\s*[:;]\s*/).first.to_s
    [ main.downcase.gsub(volume, "").gsub(/[^a-z0-9]+/, " ").strip[0, 60], (hit[:volume].presence || hit[:title].to_s[volume, 1]).to_s.downcase[/[ivxlc\d]+\z/] ]
  end

  def row(hit, rank:, outcome:, reason:)
    { target: @target.key, provider: hit[:provider], identifier: hit[:identifier], title: hit[:title].truncate(500), author: hit[:author],
      year: hit[:year], volume: hit[:volume], subjects: hit[:subjects].first(8), found_by: hit[:found_by], downloads: hit[:downloads],
      score: hit[:score], score_reasons: hit[:score_reasons], rank:, outcome:, reason:, text_url: hit[:text_url], text_bytes: hit[:text_bytes],
      source_url: hit[:source_url], find_version: VERSION }
  end
end

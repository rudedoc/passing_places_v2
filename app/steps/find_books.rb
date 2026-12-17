# Step 0, first half. Finds books about a target (a county, or a smaller place
# within one: config/targets.yml) in the Internet Archive's catalogue and
# Project Gutenberg's, scores every hit by its catalogue record, and keeps those
# that score ENOUGH for RankBooks to order. Nothing is downloaded or read here.
#
# The score filters and does not rank: it ranked barely better than chance
# against dark_drive's decisions (FINDINGS, 17 December). Every hit is saved,
# kept or turned away, and why. A hit found again keeps its row, and with it
# RankBooks' paid-for verdict.
class FindBooks
  VERSION = "find-v3"
  THROUGH = 1930
  PER_QUERY = 10
  ENOUGH = 3 # the target named, and one more sign
  GOOD = /\b(?:histor|antiquit|ancient|annals|survey|topograph|parish|dioces|abbey|monaster|castle|legend|folk|tales|traditions|tour|rambles|excursion|guide|sketches|memorials|recollections|memoir|diar|saint|ruins|round tower|names of places)\w*/i
  BAD = /\b(?:reports?|returns?|bills?|acts?|statutes?|minutes|evidence|commissions?|commissioners|accounts|catalogues?|directory|directories|almanacs?|census|valuations?|index|schemes?|programmes?|sermons?|discourses?|poems?|poetry|verses|a tale|a novel|a romance|magazines?|medical|regulations|correspondence|taxation|poor law|souvenir|a tragedy|a comedy|plays?|drama|charges? delivered|pastoral address)\b/i

  def self.call(target, archive: InternetArchive.new, gutenberg: Gutenberg.new) = new(target, archive, gutenberg).call

  def initialize(target, archive, gutenberg)
    @target = target
    @archive = archive
    @gutenberg = gutenberg
    @ours = Book.pluck(:provider, :provider_id, :slug).to_h { |provider, id, slug| [ [ provider, id ], slug ] }
    @copies = Book.pluck(:title, :slug).to_h { |title, slug| [ Candidate.copy_key(title), slug ] }
  end

  def call
    hits = (archive_hits + gutenberg_hits).group_by { |hit| [ hit[:provider], hit[:identifier] ] }.map do |_, same|
      same.first.merge(found_by: same.flat_map { |hit| hit[:found_by] }.uniq)
    end
    ranked = hits.map { |hit| scored(hit) }.sort_by { |hit| [ -hit[:score], -hit[:downloads].to_i, hit[:identifier] ] }
    rows = ranked.each_with_index.map do |hit, index|
      outcome, reason = judge(hit)
      row(hit, rank: index + 1, outcome:, reason: "Rank #{index + 1} of #{ranked.size}. #{reason}")
    end
    found = rows.to_set { |row| [ row[:provider], row[:identifier] ] }
    Candidate.transaction do
      gone = Candidate.where(target: @target.key).pluck(:id, :provider, :identifier).reject { |_, provider, id| found.include?([ provider, id ]) }
      Candidate.where(id: gone.map(&:first)).delete_all
      Candidate.upsert_all(rows, unique_by: %i[target provider identifier]) if rows.any?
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

      record.except(:shelves).merge(provider: "gutenberg", found_by:, source_url: "https://www.gutenberg.org/ebooks/#{record[:identifier]}")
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

  def judge(hit)
    ours = @ours[[ hit[:provider], hit[:identifier] ]]
    copy = @copies[Candidate.copy_key(hit[:title], hit[:volume])]
    return [ "turned_away", "Already a book: #{ours}." ] if ours
    return [ "turned_away", "Another copy of a book we have: #{copy}." ] if copy
    return [ "turned_away", "Its record scores #{hit[:score]}: RankBooks takes those scoring #{ENOUGH} or more." ] if hit[:score] < ENOUGH

    [ "kept", "Kept for RankBooks to order: its record scores #{hit[:score]}." ]
  end

  def row(hit, rank:, outcome:, reason:)
    { target: @target.key, provider: hit[:provider], identifier: hit[:identifier], title: hit[:title].truncate(500), author: hit[:author],
      year: hit[:year], volume: hit[:volume], subjects: hit[:subjects].first(8), found_by: hit[:found_by], downloads: hit[:downloads],
      score: hit[:score], score_reasons: hit[:score_reasons], rank:, outcome:, reason:, source_url: hit[:source_url], find_version: VERSION }
  end
end

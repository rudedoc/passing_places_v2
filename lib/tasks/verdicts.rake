# The verdicts on where published stories were put (Verdicts, db/verdicts.tsv).
# Neither task changes the database: report counts the verdicts and writes the
# stories left to judge, record keeps a judge's verdicts with each story's mark.
namespace :verdicts do
  def published_stories = Story.publishable.includes(:book, extraction: :passage, lookup: { choice: [ :place, { pin: :landmark } ] })

  desc "Count the verdicts on published stories, by story and by name, and write those left to judge (JUDGE=hand adds that judge's)"
  task report: :environment do
    stories = published_stories.order(:id).to_a
    rows = Verdicts.rows
    states = stories.group_by { |story| Verdicts.state(story, rows[story.id]) }
    fresh = states.fetch(:fresh, [])
    tally = fresh.map { |story| rows[story.id].verdict }.tally
    puts "published #{stories.size}: judged #{fresh.size}, stale #{states.fetch(:stale, []).size}, never judged #{states.fetch(:unjudged, []).size}"
    Verdicts::KINDS.each { |kind| puts format("  %-9s %5d  %5.1f%%", kind, tally[kind].to_i, 100.0 * tally[kind].to_i / [ fresh.size, 1 ].max) }
    held = Verdicts::HELD.sum { |kind| tally[kind].to_i }
    puts "  the map leaves out the #{held} judged #{Verdicts::HELD.join(' or ')}: #{stories.size - held} published"
    names = fresh.group_by { |story| [ story.place_name.to_s.downcase.squish, Verdicts.mark(story).first ] }
    right = names.count { |_, group| group.all? { |story| rows[story.id].verdict == "right" } }
    puts "  by name: #{names.size} decisions (a name and its mark), #{right} right throughout (#{(100.0 * right / [ names.size, 1 ].max).round(1)}%)"

    again = states.fetch(:stale, []) + states.fetch(:unjudged, []) + fresh.select { |story| ENV["JUDGE"] && rows[story.id].judge == ENV["JUDGE"] }
    again = again.sort_by { |story| [ story.book.slug, story.extraction.passage.position, story.position ] }
    path = Rails.root.join("tmp/verdicts/to_judge.txt")
    FileUtils.mkdir_p(path.dirname)
    path.write([ Verdicts::BRIEF, *again.map { |story| Verdicts.entry(story) } ].join("\n"))
    puts "#{again.size} to judge, in #{path}"
  end

  desc "Keep a judge's verdicts, from a file of lines id, verdict, cause, note (tab-separated), with each story's mark now"
  task :record, [ :file, :judge ] => :environment do |_, args|
    judge = args[:judge].presence || abort("name the judge: verdicts:record[file,judge]")
    lines = File.readlines(args[:file]).map { |line| line.chomp.split("\t", 4) }.select { |id, *| id.to_s.match?(/\A\d+\z/) }
    stories = published_stories.where(id: lines.map(&:first)).index_by(&:id)
    missing = lines.map { |id, *| id.to_i } - stories.keys
    abort "not published: #{missing.join(', ')}" if missing.any?

    Verdicts.record!(lines.to_h { |id, verdict, cause, note| [ stories.fetch(id.to_i), [ verdict, cause, note ] ] }, judge:)
    puts "#{lines.size} verdicts kept from #{judge}"
  end
end

require "net/http"

namespace :books do
  desc "Step 0: search for books about a target in config/targets.yml (every target if none named); downloads no text"
  task :find, [ :target ] => :environment do |_, args|
    (args[:target] ? [ Target.find(args[:target]) ] : Target.all).each do |target|
      candidates = FindBooks.call(target)
      counts = candidates.reorder(nil).group(:outcome).count.map { |outcome, count| "#{outcome.tr('_', ' ')} #{count}" }
      puts "#{target.key}: #{candidates.size} found (#{counts.join(', ')})"
      candidates.where(outcome: "shortlisted").each { |candidate| puts "  #{candidate.rank}. #{candidate.title.truncate(80)} (#{candidate.year || '?'}) #{candidate.score_reasons.join('; ')}" }
    end
  end

  desc "Record the books in config/books.yml, with their original texts"
  task import: :environment do
    YAML.load_file(Rails.root.join("config/books.yml")).each do |entry|
      provider = entry.fetch("provider")
      path = Rails.root.join("storage/books/#{provider}/#{entry['provider_id']}.txt")
      unless path.exist?
        puts "fetching #{entry['text_url']}"
        FileUtils.mkdir_p(path.dirname)
        File.binwrite(path, Net::HTTP.get(URI(entry["text_url"])))
      end
      bytes = File.binread(path)
      sha256 = Digest::SHA256.hexdigest(bytes)
      abort "#{path}: SHA-256 #{sha256} is not the #{entry['sha256']} recorded" unless sha256 == entry["sha256"]

      text = bytes.dup.force_encoding("UTF-8")
      text = bytes.encode("UTF-8", "Windows-1252") unless text.valid_encoding?
      source_url = provider == "gutenberg" ? "https://www.gutenberg.org/ebooks/#{entry['provider_id']}" : "https://archive.org/details/#{entry['provider_id']}"
      book = Book.find_or_initialize_by(provider:, provider_id: entry["provider_id"])
      book.update!(slug: entry["slug"], title: entry["title"], author: entry["author"], published_year: entry["published_year"],
                   counties: entry["counties"] || [], rights_status: entry.fetch("rights_status", "public_release"),
                   read_despite_gate: entry["read_despite_gate"],
                   source_url:, original_text: text, original_sha256: sha256)
      puts "#{book.slug}: #{text.length} characters"
    end
  end
end

namespace :places do
  desc "Copy the Logainm cache from the previous app's database (../passing_places), once"
  task import_previous: :environment do
    source = PG.connect(dbname: ENV.fetch("FROM_DB", "passing_places_development"))
    count = 0
    source.exec("SELECT raw, retrieved_at FROM places WHERE raw <> '{}'::jsonb").each do |row|
      Place.record!(JSON.parse(row["raw"]), retrieved_at: Time.zone.parse(row["retrieved_at"]))
      count += 1
    end
    source.exec("SELECT query, logainm_ids, total_count, retrieved_at FROM place_searches").each do |row|
      PlaceSearch.find_or_create_by!(query: row["query"]) do |search|
        search.logainm_ids = PG::TextDecoder::Array.new.decode(row["logainm_ids"]).map(&:to_i)
        search.total_count = row["total_count"].to_i
        search.retrieved_at = Time.zone.parse(row["retrieved_at"])
      end
    end
    puts "#{count} places, #{PlaceSearch.count} searches"
  end
end

require "csv"

# Project Gutenberg's catalogue: a copy of its pg_catalog.csv in storage, not in
# Git. Read only by FindBooks.
class Gutenberg
  PATH = Rails.root.join("storage/gutenberg/pg_catalog.csv")

  class Error < StandardError; end

  def initialize(path = PATH) = @path = path

  # Every English text: its number, title, authors, subjects and bookshelves.
  def records
    raise Error, "no Gutenberg catalogue at #{@path}: put https://www.gutenberg.org/cache/epub/feeds/pg_catalog.csv there" unless File.exist?(@path)

    @records ||= CSV.foreach(@path, headers: true, encoding: "bom|utf-8", liberal_parsing: true).filter_map do |row|
      next unless row["Type"] == "Text" && row["Language"] == "en"

      { identifier: row["Text#"], title: row["Title"].to_s.squish, author: row["Authors"].to_s.split(";").first&.strip,
        subjects: row["Subjects"].to_s.split(";").map(&:strip), shelves: row["Bookshelves"].to_s }
    end
  end
end

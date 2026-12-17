# Step 1 of 9, for a Project Gutenberg book (LoadScan loads scans). Turns the
# original text, as Gutenberg served it, into plain paragraphs separated by
# blank lines: Gutenberg's header and licence cut off and wrapped lines joined. Lists (contents, indexes) and verse keep
# their line breaks.
class LoadBook
  VERSION = "load-v1"
  PROVIDER = "gutenberg"
  START = /^\*\*\*\s*START OF (THE|THIS) PROJECT GUTENBERG EBOOK.*$/i
  FINISH = /^\*\*\*\s*END OF (THE|THIS) PROJECT GUTENBERG EBOOK.*$/i

  class Error < StandardError; end

  def self.call(book, force: false) = new(book, force:).call

  def initialize(book, force:)
    @book = book
    @force = force
  end

  def call
    raise Error, "#{@book.slug} is not from Project Gutenberg: load it with LoadScan" unless @book.provider == PROVIDER

    text = prepare(@book.original_text)
    return @book if text == @book.text

    if @book.passages.exists? && !@force
      raise Error, "#{@book.slug} has passages: loading it again deletes them and every story made from them. Pass force to do it."
    end

    Book.transaction do
      @book.passages.delete_all
      @book.update!(text:, load_version: VERSION)
    end
    @book
  end

  private

  def prepare(original)
    body = original.delete_prefix("\uFEFF").gsub(/\r\n?/, "\n")
    start = body.match(START)
    body = body[start.end(0)..] if start
    finish = body.match(FINISH)
    body = body[...finish.begin(0)] if finish

    body.split(/\n[ \t]*\n/).map { |block| paragraph(block) }.reject(&:empty?).join("\n\n")
  end

  def paragraph(block)
    lines = block.lines.map(&:strip).reject(&:empty?)
    keep_lines?(lines) ? lines.join("\n") : lines.join(" ").gsub(/\s+/, " ")
  end

  # Mostly short lines, or lines ending in page numbers: a list or verse.
  def keep_lines?(lines)
    lines.size >= 3 && lines.count { |line| line.length < 45 || line.match?(/\d\z/) } >= lines.size * 0.6
  end
end

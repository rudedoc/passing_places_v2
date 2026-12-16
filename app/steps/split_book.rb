# Step 3 of 8. Cuts a book's text into passages: runs of whole paragraphs of
# about TARGET characters that never cross a heading. Each passage keeps the
# heading above it as its chapter, and where it lies in the book's text. A list
# (contents, an index) becomes a passage of kind "list" and is not read for stories.
class SplitBook
  VERSION = "split-v1"
  TARGET = 4_000
  MAX = 6_000

  class Error < StandardError; end

  def self.call(book, force: false) = new(book, force:).call

  def initialize(book, force:)
    @book = book
    @force = force
  end

  def call
    raise Error, "#{@book.slug} is not loaded" unless @book.loaded?
    if @book.extractions.exists? && !@force
      raise Error, "#{@book.slug} has been read for stories: splitting it again deletes them. Pass force to do it."
    end

    Book.transaction do
      @book.passages.delete_all
      cut.each.with_index(1) do |passage, position|
        Passage.create!(passage.merge(book: @book, position:, split_version: VERSION))
      end
    end
    @book.passages.reload
  end

  private

  def cut
    passages = []
    current = nil
    chapter = nil
    after_heading = false

    paragraphs.each do |text, start, finish|
      if heading?(text)
        current = nil
        chapter = after_heading ? "#{chapter} — #{text}"[0, 200] : text
        after_heading = true
        next
      end
      after_heading = false

      kind = list?(text) ? "list" : "prose"
      if current.nil? || current[:kind] != kind || current_length(current) >= TARGET || finish - current[:start_offset] > MAX
        current = { chapter:, kind:, start_offset: start }
        passages << current
      end
      current[:end_offset] = finish
    end

    passages.each { |passage| passage[:text] = @book.text[passage[:start_offset]...passage[:end_offset]] }
  end

  # Each paragraph of the loaded text, with where it starts and ends.
  def paragraphs
    @book.text.enum_for(:scan, /[^\n]+(?:\n[^\n]+)*/).map do
      match = Regexp.last_match
      [ match[0], match.begin(0), match.end(0) ]
    end
  end

  def current_length(passage) = passage[:end_offset] - passage[:start_offset]

  # One short line in capitals ("CHAPTER IV", "MUCKROSS"), or one starting "Chapter".
  # Not a line ending in a page number (a contents entry) or a full stop (a
  # signature under a poem, "GERALD GRIFFIN.").
  def heading?(text)
    return false if text.include?("\n") || text.length > 90 || text.start_with?("[")
    return true if text.match?(/\A(CHAPTER|BOOK|PART)\s+[IVXLC\d]+\b/i)
    return false if text.match?(/[\d.]\z/)

    letters = text.scan(/\p{L}/)
    letters.size >= 2 && letters.none? { |letter| letter.match?(/\p{Ll}/) }
  end

  # A contents or index entry ("Aghadoe, 12"), or lines half of which end in a page number.
  def list?(text)
    lines = text.lines
    return text.length <= 100 && text.match?(/\d\z/) if lines.one?

    lines.size >= 3 && lines.count { |line| line.rstrip.match?(/\d\z/) } >= lines.size / 2.0
  end
end

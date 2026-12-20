# Step 1 of 9, for a scanned book: turns the Internet Archive's OCR text into
# plain paragraphs, as LoadBook does for Gutenberg's proofread text. It mends
# what scanning a printed page leaves behind, and nothing else:
#
# - page furniture: page numbers, running heads ("TRIM CASTLE." on every page,
#   "THE CELTIC PERIOD 55"), "Digitized by" lines and Google's notice;
# - paragraphs cut by a page break, a footnote or a caption, with whatever cut
#   them moved after;
# - words broken at a line end: "commu- nicate" becomes "communicate", while
#   "twenty- four" stays "twenty-four"; some scans break them with ¬ ("con¬ tinued");
# - stray marks standing alone (^ \ ■ •), which cannot be part of a word.
#
# Misread words ("tlie", "b\- Edward") are left as they are: MeasureBook counts them.
# Each count, with examples, is kept in books.load_report for the Text page.
class LoadScan
  VERSION = "scan-v3"
  PROVIDER = "internet_archive"

  GOOGLE_NOTICE = %r{\A\s*This is a digital copy of a book.*?books\s*\.\s*google\s*\.\s*com/?[^\n]*}m
  DIGITIZED = /Digitized by|Internet Archive|archive\.org|with funding from/i
  HEADING = /\A(CHAPTER|BOOK|PART|SECTION)\b/i
  MARK = /(?<![\p{L}\p{N}])[\^\\■•„«»<>{}~®](?![\p{L}\p{N}])/
  UNFINISHED = /[\p{Ll},;-]\z/
  FOOTNOTE = /\A(?:[*†‡§¶]|[tf] (?=\p{Lu})|\d{1,2} (?=\p{Lu}))/
  PAGE = :page

  def self.call(book, force: false, dictionary: Dictionary.default) = new(book, force, dictionary).call

  def initialize(book, force, dictionary)
    @book = book
    @force = force
    @dictionary = dictionary
    @report = Hash.new { |hash, key| hash[key] = [] }
  end

  def call
    raise LoadBook::Error, "#{@book.slug} is not a scan: its provider is #{@book.provider}" unless @book.provider == PROVIDER

    text = prepare(@book.original_text)
    return @book if text == @book.text && @book.load_version == VERSION

    if @book.passages.exists? && !@force
      raise LoadBook::Error, "#{@book.slug} has passages: loading it again deletes them and every story made from them. Pass force to do it."
    end

    Book.transaction do
      @book.passages.delete_all
      @book.update!(text:, load_version: VERSION, load_report: report)
    end
    @book
  end

  private

  def prepare(original)
    body = original.delete_prefix("\uFEFF").gsub(/\r\n?/, "\n").gsub(/[ \t]+/, " ")
    body = body.sub(GOOGLE_NOTICE) { |notice| @report["google_notice"] << notice[0, 60]; "" }
    blocks = body.split(/\n[ \t]*\n/).map { |block| block.lines.map(&:strip).reject(&:empty?) }.reject(&:empty?)
    heads = running_heads(blocks)
    blocks = blocks.map { |lines| furniture(lines, heads) }
    join_broken(blocks).map { |block| paragraph(block) }.reject(&:empty?).join("\n\n")
  end

  # Short lines that recur three or more times as blocks of their own, once page
  # numbers and punctuation are set aside: the running heads. A chapter heading
  # that matches one is lost too, unless it starts "CHAPTER" or the like.
  def running_heads(blocks)
    blocks.select(&:one?).map { |(line)| head_key(line) }.tally.select { |key, count| count >= 3 && key.present? }.keys.to_set
  end

  def head_key(line) = line.length > 70 || line.match?(HEADING) ? "" : line.gsub(/[^\p{L} ]/, "").squish.upcase

  # PAGE for a block that is page furniture, or the block's text to keep it.
  def furniture(lines, heads)
    kind = furniture_kind(lines, heads)
    return lines.join("\n") unless kind

    @report[kind] << lines.first
    PAGE
  end

  def furniture_kind(lines, heads)
    line = lines.first
    return "digitized" if line.match?(DIGITIZED) && lines.size <= 2
    return if lines.many? || line.match?(HEADING)
    return "page_numbers" if line.match?(/\A\d{1,4}\z|\A[ivxlc]{1,6}\z/)
    return "running_heads" if heads.include?(head_key(line)) || line.match?(/\A\d+ [^\p{Ll}]{4,}\z|\A[^\p{Ll}]{4,} \d+\z/)

    "fragments" if line.scan(/\p{L}/).size < 3
  end

  # Joins paragraphs that the page cut in two. A block that starts in lowercase
  # continues the nearest of the three paragraphs before it that stops mid-
  # sentence. A block after a page break continues the paragraph before the
  # page's footnotes, if that stops mid-sentence. Whatever stood between (a
  # footnote, a caption, a running head misread) goes after the joined paragraph.
  def join_broken(blocks)
    paragraphs = []
    broken = false
    blocks.each do |block|
      next broken = true if block == PAGE

      at = continues(paragraphs, block, broken)
      if at
        aside = paragraphs.slice!((at + 1)..)
        @report["paragraphs_joined"] << "#{paragraphs[at].last(30)} ⁞ #{block.first(30)}"
        @report["moved_aside"].concat(aside.map { |moved| moved.first(40) })
        paragraphs[at] = "#{paragraphs[at]}\n#{block}"
        paragraphs.concat(aside)
      else
        paragraphs << block
      end
      broken = false
    end
    paragraphs
  end

  def continues(paragraphs, block, broken)
    return unless block.match?(/\A[^\n]*\p{Ll}/)

    recent = (1..[ 3, paragraphs.size ].min).map { |back| paragraphs.size - back }
    if block.match?(/\A\p{Ll}/)
      recent.find { |at| paragraphs[at].match?(UNFINISHED) }
    elsif broken
      at = recent.find { |index| !paragraphs[index].match?(FOOTNOTE) }
      at if at && paragraphs[at].match?(UNFINISHED)
    end
  end

  def paragraph(block)
    block = block.gsub(/(\p{L}+)(?:-|¬ *)\n(\p{L}+)/) { mend(Regexp.last_match(1), Regexp.last_match(2)) }
    block = block.gsub(MARK) { |mark| @report["marks_removed"] << mark; "" }
    lines = block.lines.map(&:strip).reject(&:empty?)
    keep_lines?(lines) ? lines.join("\n") : lines.join(" ").squeeze(" ")
  end

  # A word broken at a line end. Joined if the joined word is English or a name;
  # kept hyphenated if both halves are words and the whole is not ("twenty-four"),
  # or if a capital follows ("Anglo-Norman").
  def mend(left, right)
    joined = "#{left}#{right}"
    keep = (right.match?(/\A\p{Lu}/) && left.match?(/\p{Ll}/)) ||
           (left.match?(/\A\p{Ll}/) && !@dictionary.known?(joined) && @dictionary.known?(left) && @dictionary.known?(right))
    @report[keep ? "hyphens_kept" : "words_joined"] << "#{left}-#{right}"
    keep ? "#{left}-#{right}" : joined
  end

  # As LoadBook: mostly short lines, or lines ending in page numbers, is a list or verse.
  def keep_lines?(lines)
    lines.size >= 3 && lines.count { |line| line.length < 45 || line.match?(/\d\z/) } >= lines.size * 0.6
  end

  # Each kind of change: how many, and the commonest examples.
  def report
    @report.transform_values do |items|
      { "count" => items.size, "examples" => items.tally.sort_by { |item, count| [ -count, item ] }.first(20) }
    end
  end
end

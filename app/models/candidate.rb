# A book a FindBooks search turned up for a target: kept for RankBooks to order,
# or turned away by its catalogue record, with the reason.
class Candidate < ApplicationRecord
  OUTCOMES = %w[kept turned_away].freeze

  has_one :ranking, dependent: :delete

  validates :outcome, inclusion: { in: OUTCOMES }

  # Two copies of one volume share a key: the first eight words of the title,
  # without [microform] or volume words, "Co." read as county (catalogues shorten and punctuate
  # subtitles their own ways), and the volume. Not the author, whose name each
  # catalogue writes its own way.
  def self.copy_key(title, volume = nil)
    words = /\b(?:vol(?:ume)?\.?|v\.|pt\.?|part|book)\s*([ivxlc\d]+)\b/i
    plain = title.to_s.gsub(/\[[^\]]*\]/, "")
    plain_words = plain.downcase.gsub(words, "").scan(/[a-z0-9]+/).map { |word| word == "co" ? "county" : word }
    [ plain_words.first(8).join(" "), (volume.presence || plain[words, 1]).to_s.downcase[/[ivxlc\d]+\z/] ]
  end

  # One work key is the other with words added after: one catalogue gives more
  # of the title. Five words at least, so "History of Dublin" stays itself.
  def self.same_work?(one, other)
    shorter, longer = [ one, other ].map(&:split).sort_by(&:size)
    one == other || (shorter.size >= 5 && longer.first(shorter.size) == shorter)
  end

  def copy_key = self.class.copy_key(title, volume)

  # The work, whatever the volume.
  def work_key = copy_key.first

  def volume_known? = copy_key.last.present?

  # The library's books of the same work where this record or the book gives no volume:
  # a volume we lack, or ours bound as one, as D'Alton's Drogheda was (FINDINGS, 27 December).
  def maybe_ours(library)
    library.filter_map do |title, slug|
      work, volume = self.class.copy_key(title)
      slug if self.class.same_work?(work, work_key) && (volume.blank? || !volume_known?)
    end
  end

  def kept? = outcome == "kept"
end

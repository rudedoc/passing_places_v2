# DescribePlace's result for one Logainm place: what its Wikidata entry says, or
# why there is none. Context for telling a story, never evidence of where it happened.
class WikidataEntry < ApplicationRecord
  belongs_to :place, primary_key: :logainm_id, foreign_key: :logainm_id, optional: true

  def found? = status == "found"

  def url = "https://www.wikidata.org/wiki/#{wikidata_id}"

  # The picture, from Wikimedia Commons: a small copy, and its page (author and licence).
  def thumbnail(width = 240) = image && "#{image.sub(/\Ahttp:/, 'https:')}?width=#{width}"

  def image_page = image && "https://commons.wikimedia.org/wiki/File:#{image.split('/').last}"
end

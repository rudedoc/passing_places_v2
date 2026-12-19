# Records found by a name a book uses, by any of their names, current or old (LandmarkName).
module FoundByName
  extend ActiveSupport::Concern

  class_methods do
    # [record, its name that gives the book's name, how fully] for each record that does, of
    # only the old ones (heritage-listed, historic, or under an old name) if asked. A trade
    # (OsmFeature#trade?) counts only if old.
    def named(name, around: [], old_only: false)
      patterns = LandmarkName.patterns(name).presence or return []
      where("#{name_text} ILIKE ANY (ARRAY[?])", patterns).filter_map do |record|
        next if (old_only || record.try(:trade?)) && !record.old?

        given = record.names.max_by { |one| LandmarkName.score(one, name, around:) }
        score = LandmarkName.score(given, name, around:)
        [ record, given, score ] if score.positive?
      end
    end
  end
end

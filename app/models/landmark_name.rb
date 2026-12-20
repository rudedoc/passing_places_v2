# Whether a record's name is a name a book uses. Shared by FindLandmark, which looks for the
# landmark a book names, and LookUpPlace, which asks whether OpenStreetMap holds a building or
# street of the book's name in the book's county.
module LandmarkName
  module_function

  # Words of a name that say what a place is, not which: a name of these alone names nothing.
  GENERIC = %w[the of at in a an and saint st s old county city castle keep abbey church churchyard graveyard cemetery
               bridge well holy cross high round tower gate priory friary monastery cathedral chapel ruins ruin].freeze
  # Words for a kind of building: a record named by these alone, and by GENERIC words, names
  # nothing ("Hospital 1" is not the Royal Hospital; "Dublin City Hall" is the City Hall).
  BUILDINGS = %w[hospital house hall school college library theatre hotel academy barracks prison gaol market].freeze
  # Words a book may leave out of a name: the Royal College of Surgeons in Ireland, Upper Sackville Street.
  PASSED = %w[the of at in on a an and co ltd limited royal ireland irish upper lower].freeze
  # OpenStreetMap's other names for a feature: in English, old ("old_name:1750-1921"), alternative, official.
  OTHER_NAMES = /\A(name:en|bridge:name|alt_name|official_name|short_name|loc_name|old_name(:.+)?)\z/

  def names(name, tags = {}) = [ name, *tags.select { |key, _| key.match?(OTHER_NAMES) }.values ].compact_blank.uniq

  # How fully a record's name is the book's name: the number of its words, or 0 unless each is in
  # the book's name and each word of the book's name that says which is in it ("The Hibernian"
  # is not the Royal Hibernian Hotel). Words of the place it lies in, of rank and of side are
  # passed over: "Dublin City Hall" in Dublin is the City Hall, and "Upper Sackville Street" is
  # Sackville Street. Initials ("G.P.O.") give a name whose words begin with them.
  def score(given, name, around: [])
    if (letters = initials(name))
      words = tokens(given) - %w[of the and]
      return words.map { |word| word[0] }.join == letters ? words.size : 0
    end
    passed = PASSED + around.flat_map { |place| tokens(place) }
    wanted, said = tokens(given) - passed, tokens(name) - passed
    return 0 if (wanted - GENERIC).empty? || (tokens(given) - GENERIC - BUILDINGS).empty?

    both = within?(wanted, said) && within?(said - GENERIC, wanted)
    both ? wanted.size : 0
  end

  def within?(words, others) = words.all? { |word| others.any? { |other| same_word?(word, other) } }

  # Every word of the book's name, a kind's too, is in the record's: a street says which it is by
  # all its words ("Abbey-street" is not a mural "On the Street", nor "O'Connell Bridge" a pub).
  def every_word?(given, name, around: [])
    passed = PASSED + around.flat_map { |place| tokens(place) }
    within?(tokens(name) - passed, tokens(given) - passed)
  end

  # The book's words name a landmark: every word of its name that says which it is
  # ("his own Castle of Trim" names Trim Castle).
  def named?(name, words)
    wanted = tokens(name.to_s.sub(/\(.*?\)/, "")) - GENERIC
    wanted.any? && within?(wanted, tokens(words))
  end

  # Patterns for ILIKE, one of which every record of the name matches: its words that say
  # which, by their first five letters, or its initials in order.
  def patterns(name)
    return [ "#{initials(name).chars.join('% ')}%" ] if initials(name)

    (tokens(name) - PASSED - GENERIC).map { |token| "%#{token[0, 5]}%" }.uniq
  end

  # A name of one word that says which ("the Boyne", "the Lower Castle Yard"): in a whole county,
  # as likely a viewpoint or a shop of the name as the place the book means.
  def one_word?(name) = !initials(name) && (tokens(name) - PASSED - GENERIC).size <= 1

  # "G.P.O." or "GPO": two to five capitals, dotted or not.
  def initials(name) = name.to_s.strip.match?(/\A(\p{Lu}\.?){2,5}\z/) ? name.delete(".").strip.downcase : nil

  def tokens(text) = text.to_s.downcase.delete("'’").scan(/[[:alpha:]]{2,}/)

  # The same word, spelt a letter apart, or two in words of eight or more, the first five letters
  # alike (Bulloch and Bullock, Dunsoughly and Dunsoghly; not Curragh and Curran's, Peter's and
  # Peterson, Ballysonan and Ballyteague).
  def same_word?(one, other)
    return true if one == other
    return false unless one.size >= 5 && other.size >= 5 && one[0, 5] == other[0, 5]

    DidYouMean::Levenshtein.distance(one, other) <= ([ one.size, other.size ].min >= 8 ? 2 : 1)
  end
end

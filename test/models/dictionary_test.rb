require "test_helper"

class DictionaryTest < ActiveSupport::TestCase
  test "a word is known through its plain form" do
    dictionary = Dictionary.new(%w[carve incur stone])

    assert dictionary.known?("carved")
    assert dictionary.known?("incurred")
    assert dictionary.known?("Stones")
    assert_not dictionary.known?("tlie")
  end

  test "a word known only with a capital is a name" do
    dictionary = Dictionary.new(%w[Brigid high])

    assert dictionary.known?("Brigid")
    assert_not dictionary.common?("Brigid")
    assert dictionary.common?("High")
  end

  test "and through the plain form of a plural, a comparative or a -men, but a fragment is not a comparative" do
    dictionary = Dictionary.new(%w[felony busy pleasant wise highwayman bivouac the thin])

    %w[felonies busiest pleasantest wisest highwaymen bivouacked thinnest].each { |word| assert dictionary.known?(word), word }
    assert_not dictionary.known?("ther"), "a fragment, not \"the\" compared"
  end

  test "the vocabulary keeps the lowercase words that two books use, not one book's misprints" do
    words = Dictionary.vocabulary([ "The colour of the feet, at Trim.", "Their colour; tlie feet.", "colour" ])

    assert_equal %w[colour feet], words, "\"the\" is lowercase in one text only, \"tlie\" and \"at\" in one only"
  end
end

require "test_helper"

class DictionaryTest < ActiveSupport::TestCase
  test "a word is known through its plain form" do
    dictionary = Dictionary.new(%w[carve incur stone])

    assert dictionary.known?("carved")
    assert dictionary.known?("incurred")
    assert dictionary.known?("Stones")
    assert_not dictionary.known?("tlie")
  end

  test "the vocabulary keeps the lowercase words that two books use, not one book's misprints" do
    words = Dictionary.vocabulary([ "The colour of the feet, at Trim.", "Their colour; tlie feet.", "colour" ])

    assert_equal %w[colour feet], words, "\"the\" is lowercase in one text only, \"tlie\" and \"at\" in one only"
  end
end

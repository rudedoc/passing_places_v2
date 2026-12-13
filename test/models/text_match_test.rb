require "test_helper"

class TextMatchTest < ActiveSupport::TestCase
  test "a quote may differ only in punctuation and spacing" do
    text = "The yew--so the friars said--was never to be cut."
    assert TextMatch.quote_in?("The yew, so the friars said, was never", text)
    assert_not TextMatch.quote_in?("the yew, so the friars said, was never", text), "capitals must match"
    assert_not TextMatch.quote_in?("The yew which the friars said", text)
  end

  test "names match whole words in any capitals" do
    assert TextMatch.words_in?("ross castle", "They came to ROSS CASTLE at dusk.")
    assert_not TextMatch.words_in?("Ross", "They walked across the lake.")
    assert TextMatch.words_in?("O'Sullivan's Punchbowl", "nothing here", "O’Sullivan’s Punchbowl")
  end
end

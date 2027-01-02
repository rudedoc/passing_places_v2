require "test_helper"

# The marks of a book's sentences put right, and never its words.
class PunctuationTest < ActiveSupport::TestCase
  def assert_tidied(pairs) = pairs.each { |scanned, tidied| assert_equal tidied, Punctuation.tidy(scanned) }

  test "makes straight and curly quotation marks alike, with the space on the right side" do
    assert_tidied 'opposite " Ireland\'s Eye."' => "opposite “Ireland's Eye.”", "The “ pattern ” day" => "The “pattern” day",
                  'the "plain of the oaks" (now Durrow)' => "the “plain of the oaks” (now Durrow)", "than '' forecasting the hurt'', they" => "than “forecasting the hurt”, they",
                  '(" The Life of Buncle," p. 87)' => "(“The Life of Buncle,” p. 87)", "‘‘I only want this,” said he" => "“I only want this,” said he"
  end

  test "closes a quotation that runs on past the sentences, and opens one begun before them" do
    assert_tidied 'The book states, " that in 1339 it was dark.' => "The book states, “that in 1339 it was dark.”",
                  "Three days I rested there.\" (\" The Life,\" p. 87.)" => "“Three days I rested there.” (“The Life,” p. 87.)"
  end

  test "drops the marks an old newspaper opened every line of a quotation with" do
    assert_tidied 'we learn: — " Yesterday " morning a coach was attacked by " banditti, who rescued three of " the men from them."' =>
                    "we learn: — “Yesterday morning a coach was attacked by banditti, who rescued three of the men from them.”",
                  'in his words, " the rebels fell upon them, killed "some, and wounded others, myself escaping " by our horses.' =>
                    "in his words, “the rebels fell upon them, killed some, and wounded others, myself escaping by our horses.”",
                  'erected by Mapas, June, 1742." " Repaired by " Warren, Esq."' => "“erected by Mapas, June, 1742.” “Repaired by Warren, Esq.”",
                  'The " Relatio " of the Jesuits says: " He was forced away."' => "The “Relatio” of the Jesuits says: “He was forced away.”",
                  'in 1758."— Bishop Mant\'s " History," Vol. II.' => "“in 1758.”— Bishop Mant's “History,” Vol. II."
  end

  test "has no marks round the whole of them, which whoever quotes them gives" do
    assert_tidied '" It was erected for Sir Philip.' => "It was erected for Sir Philip.", "They took a sword.”" => "They took a sword.",
                  '"He came," said she, "and went."' => "“He came,” said she, “and went.”"
  end

  test "keeps the space beside a dash, and none where there was none" do
    assert_tidied 'They relate: — "Donough was taken" — and so' => "They relate: — “Donough was taken” — and so", 'he said--"Go"--and went' => "he said—“Go”—and went"
  end

  test "drops the printer's underscores and footnote numbers, and reads a brace as a bracket" do
    assert_tidied "Omagh.† He went _upstairs in a tent_,[4] and" => "Omagh. He went upstairs in a tent, and", "{Cnoc an bhogha) is" => "(Cnoc an bhogha) is",
                  "repaired the town,, it" => "repaired the town, it", "the river [in 1741] rose" => "the river [in 1741] rose",
                  "[7] The Annals, on Thursday [30], say" => "The Annals, on Thursday [30], say"
  end

  test "finds what no voice could say, and not a name, a date, a sum or Latin" do
    { "In 13t>0 the Provost" => "13t>0", "an?//// n adherence" => "an?////", "the ParUament sat" => "ParUament", "in Dublin bv General" => "bv", "to the sea b and" => "b" }.each do |text, piece|
      assert_includes Punctuation.garbled(text), piece
    end
    [ "MacMahon and FitzGerald, 8th of May, £6,000, 12s. 4d.", "Cros na nGael, i.e. the cross, p. 4, vol. ii.", "hunc tu Romane caveto", "O'Neill, 1/2 a mile & more", "I saw a man; O, he ran" ].each do |text|
      assert_empty Punctuation.garbled(text), text
    end
  end
end

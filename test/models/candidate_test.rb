require "test_helper"

class CandidateTest < ActiveSupport::TestCase
  test "a copy key is a work's first eight words and its volume, however the catalogue writes them" do
    assert_equal Candidate.copy_key("The battle of the Boyne, together with an account"), Candidate.copy_key("The Battle of the Boyne : together with an account")
    assert_equal [ "history of the diocese of meath", "1" ], Candidate.copy_key("History of the Diocese of Meath, vol. 1")
    assert_equal [ "a history of the county dublin", "4" ], Candidate.copy_key("A history of the county Dublin [microform] pt. 4")
    assert_equal Candidate.copy_key("Journal of the Co. Kildare Archaeological Society").first, Candidate.copy_key("Journal of the County Kildare Archaeological Society").first
    assert_not_equal Candidate.copy_key("A statistical survey of the county of Meath").first, Candidate.copy_key("A statistical survey of the county of Kildare").first
    assert_nil Candidate.copy_key("The Book of Kells").last
  end

  test "a work is the same when one catalogue gives more of its title" do
    short, long = [ "Journal of the County Kildare Archaeological Society", "Journal of the Co. Kildare archaeological society and surrounding districts" ].map { |title| Candidate.copy_key(title).first }
    assert Candidate.same_work?(short, long)
    assert Candidate.same_work?("history of dublin", "history of dublin")
    assert_not Candidate.same_work?("history of dublin", "history of dublin castle")
    assert_not Candidate.same_work?("a history of the county dublin the people", "a history of the county dublin donnybrook booterstown")
  end
end

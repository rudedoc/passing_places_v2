require "test_helper"

class DescribePlaceTest < ActiveSupport::TestCase
  test "keeps the best known entry giving the place's Logainm id, and what it says" do
    place = Place.record!(logainm(7, "Trim Castle", category: "castle", county: "Meath"))
    client = FakeWikidata.new(7 => [
      wikidata_row("Q1", "Trim Castle", links: 12, itemDescription: "Irish castle", ga: "Caisleán Bhaile Átha Troim", kindLabel: "castle",
                   inception: "1172-01-01T00:00:00Z", image: "http://commons.wikimedia.org/wiki/Special:FilePath/Trim.jpg",
                   article: "https://en.wikipedia.org/wiki/Trim_Castle"),
      wikidata_row("Q1", "Trim Castle", links: 12, itemDescription: "Irish castle", kindLabel: "archaeological site"),
      wikidata_row("Q2", "Trim Castle keep", links: 0)
    ])

    entry = DescribePlace.call(place, client:)

    assert_equal "found", entry.status
    assert_equal "Q1", entry.wikidata_id
    assert_equal "Irish castle", entry.description
    assert_equal "Caisleán Bhaile Átha Troim", entry.name_ga
    assert_equal [ "archaeological site", "castle" ], entry.kinds
    assert_equal "1172", entry.inception
    assert_equal "https://en.wikipedia.org/wiki/Trim_Castle", entry.wikipedia_url
    assert_equal "https://commons.wikimedia.org/wiki/File:Trim.jpg", entry.image_page
    assert_equal 2, entry.entry_count
    assert_equal [ 7 ], client.asked, "asked by Logainm id, not by name"
  end

  test "saves none when no entry gives the id, and the failure when Wikidata fails" do
    place = Place.record!(logainm(8, "Knockmaroon"))

    assert_equal "none", DescribePlace.call(place, client: FakeWikidata.new({})).status
    entry = DescribePlace.call(place, client: FakeWikidata.new(8 => Wikidata::Error.new("Wikidata query → 503")))

    assert_equal "failed", entry.status
    assert_equal "Wikidata query → 503", entry.reason
    assert_equal 1, WikidataEntry.where(logainm_id: 8).count, "describing again replaces the entry"
  end
end

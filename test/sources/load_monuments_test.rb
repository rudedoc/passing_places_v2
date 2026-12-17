require "test_helper"

class LoadMonumentsTest < ActiveSupport::TestCase
  SMR = <<~CSV
    id,OBJECTID,ENTITY_ID,CLASS_CODE,SMRS,COUNTY,TOWNLAND,ZONE_ID_1,ITM_E,ITM_N,LONGITUDE,LATITUDE,MONUMENT_CLASS,FIRST_EDITION,LATEST_EDITION,WEBSITE_LINK,WEB_NOTES,REFERENCES_
    1,1,ME1,CAST,ME036-048004-,MEATH,TRIM,R1,680208,757053,-6.7898,53.55432,Castle - Anglo-Norman masonry castle,,,https://example.ie/1,A great keep.,Sweetman 1978
    2,2,ME2,WELL,ME036-050----,MEATH,TRIM,R2,680500,757100,-6.7853,53.5547,Ritual site - holy well,,,https://example.ie/2,,
    3,3,DU3,BRID,DU014-001----,DUBLIN,FINGLAS EAST,R3,0,0,-15.81731,46.48818,Bridge,,,https://example.ie/3,,
  CSV
  WRECKS = <<~CSV
    Wreck Name,Wreck No,Classification,Place of Loss,Date of Loss,DD_Lat,DD_Long,Source of Co-ordinate,Description,Record Source,Date_of_Loss_Year_Only
    Actur,W00001,Schooner,Carlingford Bar,28/12/1894,0,0,,Stranded en route.,Bourke 1994,1894
    Tayleur,W00002,Clipper,Lambay Island,21/01/1854,53.4883,-6.0167,Survey,Lost on Lambay.,Larn 2002,1854
  CSV

  def load(service)
    Dir.mktmpdir do |dir|
      File.write(smr = File.join(dir, "smr.csv"), SMR)
      File.write(wrecks = File.join(dir, "wrecks.csv"), WRECKS)
      LoadMonuments.call(smr:, wrecks:, service:)
    end
  end

  test "one row for each record, named and listed from the smaller datasets, replacing the last load" do
    Monument.create!(source: "smr", ref: "OLD", kind: "Gone")
    service = FakeHeritageData.new(
      "NMSMonumentsToVisit" => [ { "SMRS" => "ME036-048004-", "NAME" => "Trim Castle, County Meath", "LOCALITY" => "Trim", "MONUMENT_CLASS" => "Castle - Anglo-Norman masonry castle" } ],
      "National_Monuments_Service_Holy_Wells" => [
        { "SMRS" => "ME036-050----", "MONUMENT_T" => "Ritual site - holy well", "ITM_E" => 680500, "ITM_N" => 757100 },
        { "SMRS" => "DU018-060026-", "MONUMENT_T" => "Ritual site - holy well", "COUNTY" => "DUBLIN", "TOWNLAND" => "SAINT JAMES",
          "ITM_E" => 713000, "ITM_N" => 733900, "latitude" => 53.3417, "longitude" => -6.2931 }
      ],
      "UNESCOHeritageSites/2" => [ { "UNESCO_ID" => "659", "Name" => "Bru na Boinne Core Boundary", "Descrptn" => "Boundary", "latitude" => 53.7036, "longitude" => -6.4592 } ]
    )

    assert_equal({ "smr" => 4, "wreck" => 2, "world_heritage" => 1 }, load(service))
    assert_not Monument.exists?(ref: "OLD")

    castle = Monument.find_by!(ref: "ME036-048004-")
    assert_equal [ "Trim Castle", "Trim", [ "monuments_to_visit" ] ], [ castle.name, castle.locality, castle.lists ]
    assert_equal [ 53.55432, -6.7898 ], [ castle.latitude.to_f, castle.longitude.to_f ]
    assert_equal [ "A great keep.", "Sweetman 1978" ], [ castle.notes, castle.citations ]
    assert_equal %w[smr monuments_to_visit], castle.raw.keys

    assert_equal [ "holy_wells" ], Monument.find_by!(ref: "ME036-050----").lists
    listed_only = Monument.find_by!(ref: "DU018-060026-")
    assert_equal [ "Ritual site - holy well", "SAINT JAMES", 53.3417 ], [ listed_only.kind, listed_only.townland, listed_only.latitude.to_f ]

    assert_nil Monument.find_by!(ref: "DU014-001----").latitude, "ITM 0, 0 is unlocated, whatever its latitude says"
    assert_nil Monument.find_by!(ref: "W00001").latitude
    tayleur = Monument.find_by!(ref: "W00002")
    assert_equal [ "Tayleur", "Clipper", "Lambay Island", 1854 ], [ tayleur.name, tayleur.kind, tayleur.locality, tayleur.year ]
    assert_equal [ "Bru na Boinne", "https://whc.unesco.org/en/list/659" ], Monument.find_by!(source: "world_heritage").slice(:name, :url).values
    assert_equal({ "holy_wells" => 2, "monuments_to_visit" => 1 }, Monument.list_counts)
  end

  test "near finds those within the distance, nearest first, with their distance" do
    load(FakeHeritageData.new({}))

    near = Monument.near(53.55432, -6.7898, 500).to_a
    assert_equal [ "ME036-048004-", "ME036-050----" ], near.map(&:ref)
    assert_equal [ 0, 300 ], near.map { |monument| monument.metres.to_i.round(-2) }
    assert_equal [ "ME036-048004-" ], Monument.near(53.55432, -6.7898, 200).map(&:ref)
  end
end

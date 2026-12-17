# A record of the National Monuments Service (archaeology.ie, CC BY 4.0): a monument of the
# Sites and Monuments Record, a wreck, or a World Heritage property. Loaded by LoadMonuments.
class Monument < ApplicationRecord
  include Located

  SOURCES = { "smr" => "Sites and Monuments Record", "wreck" => "Wreck Inventory of Ireland", "world_heritage" => "World Heritage properties" }.freeze

  # How many records each list holds: holy wells, stone circles and the rest.
  def self.list_counts = from("monuments, unnest(lists) AS list").group("list").count
end

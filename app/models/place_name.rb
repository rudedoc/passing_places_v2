# A place's name as it is said in a sentence: "the Hill of Tara", "the Custom House", "the
# Ward", where the records have "Hill of Tara", "Custom House" and "The Ward".
module PlaceName
  OF = /\A(?:Hill|Rath|Gap|Glen|Pass|Dun|Houses|University) of /
  # No rule tells the Black Abbey from Bective Abbey: a new one is added when it is met.
  THE = [ "Black Abbey", "Black Friary", "Coombe", "Custom House", "Devil's Glen", "Devil's Punch Bowl", "Forradh", "Four Courts",
          "General Post Office", "Maiden Rock", "Maiden Tower", "Muglins", "Naul", "Phoenix Park", "Royal College of Surgeons in Ireland",
          "Shelbourne Hotel", "South City Markets", "Strawberry Beds", "Town Bridge", "Viceregal Lodge", "Ward", "Yellow Steeple",
          "Zoological Gardens Dublin" ].to_set.freeze

  module_function

  def the(name)
    return name.sub(/\AThe /, "the ") if name.match?(/\A[Tt]he /)

    name.match?(OF) || name.match?(/\A\p{Ll}/) || THE.include?(name) ? "the #{name}" : name
  end

  # Without a record's notes: "Castle Eve (ruins)", "Saint Mary's (part)", a second spelling after a semicolon.
  def plain(name) = name.sub(/\s*[(;].*\z/, "")
end

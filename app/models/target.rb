# A place books are searched for, from config/targets.yml: a county, or a
# smaller place within one (county: names it). Towns are searched with an
# Ireland guard, terms without one: a term is chosen for being distinctive.
Target = Data.define(:key, :name, :county, :towns, :terms) do
  def self.all(path = Rails.root.join("config/targets.yml"))
    YAML.load_file(path).map do |key, entry|
      new(key:, name: entry.fetch("name"), county: entry["county"], towns: Array(entry["towns"]), terms: Array(entry["terms"]))
    end
  end

  def self.find(key) = all.find { |target| target.key == key } || raise(KeyError, "no target #{key} in config/targets.yml")

  def place? = county.present?

  def names = [ name, *towns, *terms ]
end

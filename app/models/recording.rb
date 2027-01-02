# RecordStories' reading, by a voice, of what the phone says of a story (Telling): a sound
# file the phone plays in place of its own voice, or why there is none. The file is named by
# a fingerprint of the voice, the model and the very words read, so one whose words have
# changed since is never played, and words read once are never paid for again.
class Recording < ApplicationRecord
  OUTCOMES = %w[recorded failed skipped].freeze
  # How the voice is to say a name it gets wrong, respelt: config/pronunciations.yml.
  PRONUNCIATIONS = YAML.load_file(Rails.root.join("config/pronunciations.yml")).freeze

  class_attribute :folder, default: Rails.root.join("public/recordings"), instance_accessor: false

  belongs_to :story

  validates :outcome, inclusion: { in: OUTCOMES }

  # What the voice is given to read: the phone's words, but names respelt, and no square
  # brackets, which the model takes for directions ("[whispers]").
  def self.script(text, pronunciations: PRONUNCIATIONS)
    text = text.tr("[]", "()")
    return text if pronunciations.blank?

    names = pronunciations.keys.sort_by { |name| -name.length }.map { |name| Regexp.escape(name) }
    text.gsub(/(?<!\p{L})(?:#{names.join('|')})(?!\p{L})/, pronunciations)
  end

  def self.sha(script) = Digest::SHA256.hexdigest([ ElevenLabs::VOICE[:id], ElevenLabs::MODEL, script ].join("\n"))
  def self.file(sha) = folder.join("#{sha}.mp3")

  def recorded? = outcome == "recorded"

  # Whether it is a reading of these words, as the voice would be given them today.
  def says?(text) = recorded? && sha == self.class.sha(self.class.script(text))

  def path = "/recordings/#{sha}.mp3"
end

# Step 13: have a voice read what the phone says of each story (Telling), once, into a file
# the phone plays in place of its own voice. A story is read again only when its words, a
# name's pronunciation, the voice or the model change. One the phone does not say is skipped.
# It spends credits: it stops at the first reading refused, or dearer than it should be.
class RecordStories
  VERSION = "record-v1"
  AT_ONCE = 3
  DEAR = 1.2 # times the credits expected of a reading: past it, the price has changed

  def self.call(stories, voice: ElevenLabs.new) = new(stories, voice:).call

  # The scripts a run would pay for: no file holds them yet.
  def self.wanted(stories) = new(stories, voice: nil).wanted.keys.reject { |script| Recording.file(Recording.sha(script)).exist? }

  def initialize(stories, voice:)
    @stories, @voice = stories, voice
    @said, @unsaid = stories.map { |story| Telling.new(story) }.partition { |telling| telling.why_not.nil? }
  end

  # The stories each script is of, less those recorded as they now stand.
  def wanted
    @wanted ||= @said.reject { |telling| telling.story.recording&.says?(telling.text) }
                     .group_by { |telling| Recording.script(telling.text) }.transform_values { |tellings| tellings.map(&:story) }
  end

  def call
    save(@unsaid.map { |telling| row(telling.story, outcome: "skipped", reason: "The phone does not say it: #{telling.why_not}.") })
    wanted.each_slice(AT_ONCE) do |slice|
      readings = slice.map { |script, stories| Thread.new { [ stories, *reading(script) ] } }.map(&:value)
      save(readings.flat_map { |stories, result, _| stories.each_with_index.map { |story, index| row(story, **result, **({ credits: 0 } if index.positive?)) } })
      stop = readings.filter_map(&:last).first
      raise stop if stop
    end
    Recording.where(story_id: @stories.map(&:id))
  end

  private

  # What came of reading a script, and the error that should end the run, if any.
  def reading(script)
    sha = Recording.sha(script)
    file = Recording.file(sha)
    read = { script:, sha:, voice: ElevenLabs::VOICE[:name], model: ElevenLabs::MODEL }
    return [ { outcome: "recorded", reason: "Read before: nothing paid.", **read, **size(file) }, nil ] if file.exist?

    answer = @voice.read(script)
    keep(file, answer.audio)
    [ { outcome: "recorded", reason: "Read by #{ElevenLabs::VOICE[:name]}.", credits: answer.credits.to_i, **read, **size(file) }, dear(script, answer.credits) ]
  rescue ElevenLabs::Error => error
    [ { outcome: "failed", reason: error.message, **read }, (error if error.is_a?(ElevenLabs::Refused)) ]
  end

  def dear(script, credits)
    expected = script.length * ElevenLabs::CREDITS_A_CHARACTER
    return if credits && credits <= expected * DEAR

    ElevenLabs::Refused.new("a reading of #{script.length} characters cost #{credits || 'an unsaid number of'} credits, not about #{expected.round}: check the price (ElevenLabs::CREDITS_A_CHARACTER)")
  end

  # Whole or not at all: a file half written would be taken for a reading.
  def keep(file, audio)
    file.dirname.mkpath
    part = file.sub_ext(".part")
    part.binwrite(audio)
    part.rename(file)
  end

  def size(file) = { bytes: file.size, seconds: (file.size / ElevenLabs::BYTES_A_SECOND.to_f).round(1) }

  def row(story, outcome:, reason:, sha: nil, script: nil, voice: nil, model: nil, seconds: nil, bytes: nil, credits: 0)
    { story_id: story.id, outcome:, reason:, sha:, script:, voice:, model:, seconds:, bytes:, credits:, record_version: VERSION }
  end

  def save(rows)
    return if rows.empty?

    Recording.transaction do
      Recording.where(story_id: rows.map { |row| row[:story_id] }).delete_all
      Recording.insert_all!(rows)
    end
  end
end

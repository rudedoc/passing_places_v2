require "test_helper"

# The phone's words read once by a voice, kept in a file named by what was read.
class RecordStoriesTest < ActiveSupport::TestCase
  # ElevenLabs: a second of sound for each script, at the usual price, or the error given.
  class FakeVoice
    attr_reader :scripts

    def initialize(credits: nil, errors: {}) = (@scripts, @credits, @errors, @lock = [], credits, errors, Mutex.new)

    def read(script)
      @lock.synchronize { @scripts << script }
      @errors.each { |words, error| raise error if script.include?(words) }
      ElevenLabs::Reading.new("\0" * ElevenLabs::BYTES_A_SECOND, @credits || (script.length * 0.4).round)
    end
  end

  setup do
    Recording.folder = Pathname(Dir.mktmpdir)
    @book = create_book(title: "Killarney Legends", counties: [ "Kerry" ])
    @yew = pinned_story(title: "The yew", quote: "the friars kept a yew tree")
  end
  teardown { Recording.folder.rmtree }

  def pinned_story(**attributes)
    story = create_story(passage: create_passage(book: @book), place_name: "Muckross", place_name_found: true, summary: "The friars kept a yew tree.", **attributes)
    PinPlace.call(ChoosePlace.call(lookup_with(story, logainm(7, "Muckross"))))
    story.reload
  end

  def words = Telling.new(@yew.reload).text

  test "reads what the phone says into a file, and does not read it again until it changes" do
    voice = FakeVoice.new
    recording = RecordStories.call([ @yew ], voice:).sole
    assert_equal [ "recorded", 1.0, (words.length * 0.4).round, "Beckie", words ], recording.values_at(:outcome, :seconds, :credits, :voice, :script)
    assert recording.says?(words) && Recording.file(recording.sha).exist?
    assert_equal "/recordings/#{recording.sha}.mp3", recording.path

    RecordStories.call([ @yew.reload ], voice:)
    assert_equal 1, voice.scripts.size, "what stands is not read again"
    Recording.delete_all
    assert_equal [ "Read before: nothing paid.", 0 ], RecordStories.call([ @yew.reload ], voice:).sole.values_at(:reason, :credits)
    assert_equal 1, voice.scripts.size, "nor what a file holds"

    @yew.update!(title: @yew.title, summary: "Augustinians of Killarney guarded something holy for centuries.")
    assert_not @yew.reload.recording.says?(words), "its words have changed"
    assert_equal [ Recording.script(words) ], RecordStories.wanted([ @yew ])
  end

  test "pays once for two stories of the same words, and skips one the phone does not say" do
    twin = pinned_story(title: "The yew again", quote: "the friars kept a yew tree")
    unsaid = create_story(quote: "words the book does not have")
    voice = FakeVoice.new
    recordings = RecordStories.call([ @yew, twin, unsaid ], voice:).index_by(&:story_id)
    assert_equal 1, voice.scripts.size
    assert_equal [ true, 0 ], [ recordings[@yew.id].credits.positive?, recordings[twin.id].credits ]
    assert_equal [ "skipped", "The phone does not say it: the book's words not found in its passage." ], recordings[unsaid.id].values_at(:outcome, :reason)
  end

  test "keeps a failure with its reason, and stops when refused, or when a reading is dear" do
    failed = RecordStories.call([ @yew ], voice: FakeVoice.new(errors: { "yew" => ElevenLabs::Error.new("ElevenLabs 500: busy") })).sole
    assert_equal [ "failed", "ElevenLabs 500: busy" ], failed.values_at(:outcome, :reason)
    assert_raises(ElevenLabs::Refused) { RecordStories.call([ @yew.reload ], voice: FakeVoice.new(errors: { "yew" => ElevenLabs::Refused.new("no credits") })) }
    assert_equal "no credits", Recording.sole.reason

    error = assert_raises(ElevenLabs::Refused) { RecordStories.call([ @yew.reload ], voice: FakeVoice.new(credits: words.length)) }
    assert_match "check the price", error.message
    assert_equal [ "recorded", words.length ], Recording.sole.values_at(:outcome, :credits), "what was paid for is kept"
  end

  test "respells the names she says wrongly, whole names only, and sends no square brackets" do
    names = { "Duleek" => "Doo-leek", "Duleek Abbey" => "Doo-leek Abbey", "Trim" => "Trimm" }
    assert_equal "At Doo-leek Abbey (1206), near Doo-leek, a trimmed Trimmer. Trimm.",
                 Recording.script("At Duleek Abbey [1206], near Duleek, a trimmed Trimmer. Trim.", pronunciations: names)
  end
end

import 'dart:async';

import '../playback/playback_models.dart';
import 'listening_models.dart';
import 'listening_ports.dart';

class DemoLocationSource implements LocationSource {
  @override
  Future<void> start({
    required void Function(LocationObservation observation) onObservation,
    required void Function(Object error) onError,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    onObservation(
      LocationObservation(
        measuredAt: DateTime.now(),
        latitude: 53.3559,
        longitude: -6.3298,
        accuracyMeters: 8,
        speedMetersPerSecond: 1.3,
        courseDegrees: 82,
        rawCourseDegrees: 82,
        hasCourse: true,
      ),
    );
  }

  @override
  Future<void> stop() async {}
}

class DemoStoryService extends StoryService {
  @override
  Future<StoryDecision> nextStory(StoryRequest request) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return const StoryDecision.play(
      StoryScript(
        deliveryId: 'preview-phoenix-park',
        title: 'The Phoenix Park',
        place: 'Dublin',
        source: 'Development fixture',
        location: StoryLocation(
          claim: 'approximate',
          latitude: 53.3586,
          longitude: -6.329,
          radiusMeters: 1000,
        ),
        transcript:
            'The Phoenix Park has carried many different versions of Dublin life '
            'across its long history. The land became a royal deer park in the '
            'seventeenth century, enclosed by a wall that still marks much of its '
            'boundary. Later, broad avenues opened the park to the city, while '
            'deer continued to move through grassland that can feel unexpectedly '
            'remote from the streets beyond the gates. '
            'Near the centre stands the Wellington Testimonial, a tall obelisk '
            'commemorating Arthur Wellesley, Duke of Wellington. Its bronze panels '
            'were cast from captured cannon, turning the material of war into a '
            'public monument. Elsewhere, the Papal Cross marks the enormous outdoor '
            'mass celebrated by Pope John Paul the Second in nineteen seventy-nine. '
            'Crowds filled the surrounding fields that day, creating an image very '
            'different from the quiet paths and grazing deer found here now. '
            'The park also holds Áras an Uachtaráin, the official residence of the '
            'President of Ireland, and Deerfield Residence, home of the United '
            'States ambassador. Dublin Zoo, sports grounds, gardens, woodland and '
            'the Magazine Fort all occupy parts of the same landscape. Each has its '
            'own boundaries, routines and history, yet a person moving through the '
            'park experiences them as fragments of one unusually large public place. '
            'This longer development narration is intended to continue while the '
            'phone is locked. Use the system media control before it finishes to '
            'confirm that Passing Places stops the speech, location updates and the '
            'active listening session together.',
      ),
    );
  }
}

class DemoSpeechEngine implements SpeechEngine {
  final _playbackEvents = StreamController<SpeechPlaybackEvent>.broadcast(
    sync: true,
  );

  @override
  String get selectedVoice => 'System voice preview';

  @override
  SpeechMetadata get metadata => const SpeechMetadata(
    engine: 'development.fixture',
    voiceIdentifier: 'fixture',
    voiceName: 'Fixture voice',
    voiceLocale: 'en-IE',
    rate: 0.48,
    platform: 'development',
    platformVersion: 'development',
    appVersion: 'development',
  );

  @override
  Stream<SpeechPlaybackEvent> get playbackEvents => _playbackEvents.stream;

  @override
  Future<void> prepare() async {}

  @override
  Future<void> speak(String text, {StoryRecording? recording}) async {
    _playbackEvents.add(
      const SpeechPlaybackEvent(
        type: SpeechPlaybackEventType.started,
        spokenCharacters: 0,
      ),
    );
    await Future<void>.delayed(const Duration(seconds: 4));
    _playbackEvents.add(
      SpeechPlaybackEvent(
        type: SpeechPlaybackEventType.completed,
        spokenCharacters: text.length,
      ),
    );
  }

  @override
  Future<void> stop() async {}
}

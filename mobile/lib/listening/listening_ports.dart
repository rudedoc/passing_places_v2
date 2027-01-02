import 'listening_models.dart';
import '../playback/playback_models.dart';

abstract interface class LocationSource {
  Future<void> start({
    required void Function(LocationObservation observation) onObservation,
    required void Function(Object error) onError,
  });

  Future<void> stop();
}

abstract class StoryService {
  /// Starts the journey, or picks it up again: the same id and start time name
  /// the same journey, and the answer says how far its counters had got.
  Future<SessionCounters> startSession({
    required String clientSessionId,
    required DateTime startedAt,
  }) async => const SessionCounters();

  /// Keeps a pause, a resume or the end for the journey's record. It must not
  /// wait for the network: the traveller's pause is immediate.
  Future<void> recordSessionEvent(SessionEvent event) async {}

  Future<void> recordRouteObservation({
    required String sessionId,
    required int sequence,
    required LocationObservation observation,
  }) async {}

  /// A story to speak now, or why the road is quiet.
  Future<StoryDecision> nextStory(StoryRequest request);

  Future<void> preparePlayback(PlaybackAttempt attempt) async {}

  Future<void> recordPlaybackEvent(PlaybackReport report) async {}

  Future<void> finishSession({required String reason}) async {}
}

/// The server has closed this journey, so it cannot be picked up again.
class JourneyClosed implements Exception {
  const JourneyClosed();

  @override
  String toString() => 'The journey has already ended.';
}

/// Keeps the journey that is under way across a restart of the app.
abstract interface class JourneyStore {
  Future<SavedJourney?> load();

  Future<void> save(SavedJourney journey);

  Future<void> clear();
}

abstract interface class SpeechEngine {
  String get selectedVoice;

  SpeechMetadata get metadata;

  Stream<SpeechPlaybackEvent> get playbackEvents;

  Future<void> prepare();

  /// Says [text], by the [recording] of it if there is one and it can be had.
  Future<void> speak(String text, {StoryRecording? recording});

  Future<void> stop();
}

enum AudioInterruptionKind {
  pause,
  duck,
  unknown,
  outputDisconnected,

  /// The interruption is over and the system says speech may continue.
  endedResume,

  /// The interruption is over, but something else has the audio now.
  endedStay,
}

abstract interface class AudioInterruptionSource {
  Stream<AudioInterruptionKind> get interruptions;
}

enum ListeningControlCommand { pause, stop, play }

abstract interface class ListeningControls {
  Stream<ListeningControlCommand> get commands;

  Future<void> startSession({required String sessionId});

  Future<void> showStory(StoryScript story);

  Future<void> showListening();

  /// The journey is paused. [releaseAudio] hands the audio back to whatever was
  /// playing before; a system interruption has already taken it.
  Future<void> showPaused({required bool releaseAudio});

  Future<void> stopSession();
}

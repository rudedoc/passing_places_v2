import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:passing_places/listening/listening_models.dart';
import 'package:passing_places/listening/listening_ports.dart';
import 'package:passing_places/playback/playback_models.dart';
import 'package:passing_places/speech/recorded_speech_engine.dart';

void main() {
  late Directory directory;
  late FakePlayer player;
  late FakePhoneVoice phone;
  late List<String> events;

  final recording = StoryRecording(
    url: Uri.parse('https://example.test/recordings/5f1e.mp3'),
    length: const Duration(seconds: 20),
  );

  http.Response sound() => http.Response.bytes(
    [1, 2, 3],
    200,
    headers: {'content-type': 'audio/mpeg'},
  );

  RecordedSpeechEngine engineFor(
    FutureOr<http.Response> Function() answer, {
    Duration patience = const Duration(seconds: 5),
  }) {
    final engine = RecordedSpeechEngine(
      phoneVoice: phone,
      player: player,
      directory: directory,
      client: MockClient((_) async => answer()),
      patience: patience,
    );
    engine.playbackEvents.listen((event) => events.add(event.type.name));
    return engine;
  }

  /// Lets the download, and the file it is written to, catch up.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 60));

  setUp(() {
    directory = Directory.systemTemp.createTempSync('recordings');
    player = FakePlayer();
    phone = FakePhoneVoice();
    events = [];
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('plays the recording in place of the phone\'s voice', () async {
    final telling = engineFor(sound).speak('A story.', recording: recording);
    await settle();
    expect(player.played.single, [1, 2, 3]);
    expect(events, ['started']);

    player.playing.complete();
    await telling;
    await settle();
    expect(events, ['started', 'completed']);
    expect(phone.spoken, isEmpty);
    expect(directory.listSync(), isEmpty, reason: 'it is not kept');
  });

  test(
    'the phone says a story that has no recording, or none to be had',
    () async {
      await engineFor(sound).speak('No recording.');
      await engineFor(() => http.Response('not here', 404))
          .speak('Missing.', recording: recording);
      await engineFor(
        () => http.Response(
          '<p>Sign in</p>',
          200,
          headers: {'content-type': 'text/html'},
        ),
      ).speak('A page.', recording: recording);
      await engineFor(() => throw const SocketException('no signal'))
          .speak('No signal.', recording: recording);

      expect(phone.spoken, [
        'No recording.',
        'Missing.',
        'A page.',
        'No signal.',
      ]);
      expect(player.played, isEmpty);
    },
  );

  test(
    'the phone says it when the recording is late, which is then never heard',
    () async {
      final answer = Completer<http.Response>();
      await engineFor(
        () => answer.future,
        patience: const Duration(milliseconds: 20),
      ).speak('A story.', recording: recording);
      expect(phone.spoken, ['A story.']);

      answer.complete(sound());
      await settle();
      expect(player.played, isEmpty);
      expect(directory.listSync(), isEmpty);
    },
  );

  test(
    'stopped while the recording is on its way, nothing is ever heard',
    () async {
      final answer = Completer<http.Response>();
      final engine = engineFor(() => answer.future);
      final telling = engine.speak('A story.', recording: recording);
      await settle();
      await engine.stop();
      await telling;

      answer.complete(sound());
      await settle();
      expect(player.played, isEmpty);
      expect(phone.spoken, isEmpty);
      expect(events, isEmpty);
      expect(directory.listSync(), isEmpty);
    },
  );

  test(
    'stopped while it sounds, it is silenced at once and not said again',
    () async {
      final engine = engineFor(sound);
      final telling = engine.speak('A story.', recording: recording);
      await settle();
      final stopping = engine.stop();
      expect(player.stops, 1, reason: 'before anything is waited for');
      await stopping;
      await telling;

      expect(events, ['started', 'cancelled']);
      expect(phone.spoken, isEmpty);
    },
  );

  test('a file that will not play is said by the phone', () async {
    player.refuses = true;
    await engineFor(sound).speak('A story.', recording: recording);
    expect(phone.spoken, ['A story.']);
    expect(events, isEmpty);
  });

  test(
    'one that breaks off part way is a failure, not told over again',
    () async {
      final telling = engineFor(sound).speak('A story.', recording: recording);
      final failed = expectLater(telling, throwsStateError);
      await settle();
      player.playing.completeError(StateError('broken'));
      await failed;
      expect(events, ['started', 'failed']);
      expect(phone.spoken, isEmpty);
    },
  );
}

class FakePlayer implements RecordingPlayer {
  final played = <List<int>>[];
  var playing = Completer<void>();
  bool refuses = false;
  int stops = 0;

  @override
  Future<void> play(File file, {required void Function() onStarted}) async {
    if (refuses) throw StateError('not a sound');
    played.add(await file.readAsBytes());
    onStarted();
    await playing.future;
  }

  @override
  Future<void> stop() async {
    stops += 1;
    if (!playing.isCompleted) playing.complete();
  }
}

class FakePhoneVoice implements SpeechEngine {
  final spoken = <String>[];

  @override
  String get selectedVoice => 'Test voice';

  @override
  SpeechMetadata get metadata => const SpeechMetadata(
    engine: 'test.engine',
    voiceIdentifier: 'test',
    voiceName: 'Test voice',
    voiceLocale: 'en-IE',
    rate: 0.5,
    platform: 'test',
    platformVersion: '1',
    appVersion: '1',
  );

  @override
  Stream<SpeechPlaybackEvent> get playbackEvents => const Stream.empty();

  @override
  Future<void> prepare() async {}

  @override
  Future<void> speak(String text, {StoryRecording? recording}) async =>
      spoken.add(text);

  @override
  Future<void> stop() async {}
}

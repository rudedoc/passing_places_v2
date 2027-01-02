import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../debug/debug_run_log.dart';
import '../listening/listening_models.dart';
import '../listening/listening_ports.dart';
import '../playback/playback_models.dart';

/// Plays one sound file at a time.
abstract interface class RecordingPlayer {
  /// Completes when the file has played to its end, or when it is stopped.
  /// [onStarted] is called once it is about to sound; an error before that
  /// means nothing was heard.
  Future<void> play(File file, {required void Function() onStarted});

  /// Silences it at once.
  Future<void> stop();
}

/// Tells a story by its recording, the same words read by a better voice, and
/// by the [phoneVoice] when it has none or the recording does not come in time.
///
/// The whole file is fetched before a word is heard, so that a weak signal
/// cannot cut a story off: what is late is only the start, which the traveller
/// is not waiting for.
class RecordedSpeechEngine implements SpeechEngine {
  RecordedSpeechEngine({
    required this.phoneVoice,
    required this.player,
    required this.directory,
    http.Client? client,
    this.patience = const Duration(seconds: 8),
  }) : _client = client ?? http.Client() {
    phoneVoice.playbackEvents.listen(_events.add, onError: _events.addError);
  }

  final SpeechEngine phoneVoice;
  final RecordingPlayer player;

  /// Where the recording being told is kept until it has been heard.
  final Directory directory;

  /// How long to wait for a recording before the phone says the words itself.
  final Duration patience;

  final http.Client _client;
  final _events = StreamController<SpeechPlaybackEvent>.broadcast(sync: true);

  /// The telling under way; completed when it is stopped.
  Completer<void>? _telling;
  bool _sounding = false;

  @override
  String get selectedVoice => phoneVoice.selectedVoice;

  @override
  SpeechMetadata get metadata => phoneVoice.metadata;

  @override
  Stream<SpeechPlaybackEvent> get playbackEvents => _events.stream;

  @override
  Future<void> prepare() => phoneVoice.prepare();

  @override
  Future<void> speak(String text, {StoryRecording? recording}) async {
    if (_telling != null) await stop();
    final telling = _telling = Completer<void>();
    try {
      if (recording != null) {
        final file = await Future.any<File?>([
          _fetch(recording, telling),
          telling.future.then((_) => null),
        ]);
        if (telling.isCompleted) return;
        if (file != null && await _play(file, text, recording, telling)) return;
        if (telling.isCompleted) return;
      }
      await phoneVoice.speak(text);
    } finally {
      if (identical(_telling, telling)) _telling = null;
    }
  }

  /// Whether the recording was heard, to its end or until it was stopped. One
  /// that breaks off once it has started is an error, not told over again.
  Future<bool> _play(
    File file,
    String text,
    StoryRecording recording,
    Completer<void> telling,
  ) async {
    var started = false;
    try {
      await Future.any([
        player.play(
          file,
          onStarted: () {
            if (telling.isCompleted) return;
            started = _sounding = true;
            debugRunEvent('recording.started', {'url': recording.url});
            _emit(SpeechPlaybackEventType.started);
          },
        ),
        telling.future,
      ]).timeout(recording.length + const Duration(seconds: 15));
      if (telling.isCompleted) return true;
      if (!started) return false;
      _sounding = false;
      debugRunEvent('recording.completed');
      _emit(SpeechPlaybackEventType.completed, characters: text.length);
      return true;
    } catch (error) {
      debugRunEvent('recording.error', {'error': error.toString()});
      unawaited(player.stop().catchError((Object _) {}));
      if (telling.isCompleted) return true;
      if (!started) return false;
      _sounding = false;
      _emit(SpeechPlaybackEventType.failed, error: error);
      rethrow;
    } finally {
      unawaited(file.delete().then((_) {}, onError: (Object _) {}));
    }
  }

  /// The recording as a file, or null when it cannot be had in time.
  Future<File?> _fetch(
    StoryRecording recording,
    Completer<void> telling,
  ) async {
    try {
      final response = await _client.get(recording.url).timeout(patience);
      if (telling.isCompleted) return null;
      final type = response.headers['content-type'] ?? '';
      if (response.statusCode != 200 || !type.startsWith('audio/')) {
        throw HttpException('${response.statusCode} $type', uri: recording.url);
      }
      final file = File('${directory.path}/${recording.url.pathSegments.last}');
      return await file.writeAsBytes(response.bodyBytes, flush: true);
    } catch (error) {
      debugRunEvent('recording.unavailable', {'error': error.toString()});
      return null;
    }
  }

  @override
  Future<void> stop() async {
    final telling = _telling;
    _telling = null;
    if (telling != null && !telling.isCompleted) telling.complete();
    if (_sounding) {
      _sounding = false;
      _emit(SpeechPlaybackEventType.cancelled);
    }
    await Future.wait([player.stop(), phoneVoice.stop()]);
  }

  void _emit(
    SpeechPlaybackEventType type, {
    int characters = 0,
    Object? error,
  }) {
    _events.add(
      SpeechPlaybackEvent(
        type: type,
        spokenCharacters: characters,
        errorCode: error == null ? null : 'recording_error',
        errorMessage: error?.toString(),
      ),
    );
  }
}

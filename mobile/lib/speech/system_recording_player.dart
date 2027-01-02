import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import 'recorded_speech_engine.dart';

/// Plays a recording through the system's player, in the audio session the
/// phone's own voice set up (`SystemSpeechEngine.prepare`): other audio is
/// turned down while it sounds, and given back after, as for that voice.
///
/// It answers no interruption itself. A call, Siri or a headphone disconnection
/// reaches the listening controller, which stops it and alone may resume.
class SystemRecordingPlayer implements RecordingPlayer {
  AudioPlayer? _player;
  int _turn = 0;

  @override
  Future<void> play(File file, {required void Function() onStarted}) async {
    final turn = ++_turn;
    final player = _player ??= AudioPlayer(
      handleInterruptions: false,
      handleAudioSessionActivation: false,
    );
    await player.setFilePath(file.path);
    if (turn != _turn) return;

    final session = await AudioSession.instance;
    final active = await session.setActive(true);
    if (turn != _turn) return;
    if (!active) throw StateError('The system refused the audio session.');

    final ended = Completer<void>();
    void fail(Object error) {
      if (!ended.isCompleted) ended.completeError(error);
    }

    final states = player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed && !ended.isCompleted) {
        ended.complete();
      }
    });
    final errors = player.errorStream.listen(fail);
    try {
      onStarted();
      unawaited(player.play().catchError(fail));
      await ended.future;
      if (turn != _turn) return;
      await player.stop();
      if (turn != _turn) return;
      await session.setActive(
        false,
        avAudioSessionSetActiveOptions:
            AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation,
      );
    } finally {
      await states.cancel();
      await errors.cancel();
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    await _player?.stop();
  }
}

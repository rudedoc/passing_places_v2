import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';

import '../listening/listening_models.dart';
import '../listening/listening_ports.dart';

class SystemListeningControls implements ListeningControls {
  SystemListeningControls._(this._handler);

  static Future<SystemListeningControls> create() async {
    final handler = _ListeningAudioHandler();
    await AudioService.init(
      builder: () => handler,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'app.passingplaces.mobile.listening',
        androidNotificationChannelName: 'Passing Places listening',
        androidNotificationChannelDescription:
            'Controls an active Passing Places listening session.',
        androidNotificationOngoing: true,
      ),
    );
    return SystemListeningControls._(handler);
  }

  final _ListeningAudioHandler _handler;

  @override
  Stream<ListeningControlCommand> get commands => _handler.commands;

  @override
  Future<void> startSession({required String sessionId}) {
    return _handler.startSession(sessionId);
  }

  @override
  Future<void> showStory(StoryScript story) {
    return _handler.showStory(story);
  }

  @override
  Future<void> showListening() => _handler.showListening();

  @override
  Future<void> showPaused({required bool releaseAudio}) {
    return _handler.showPaused(releaseAudio: releaseAudio);
  }

  @override
  Future<void> stopSession() => _handler.endSession();
}

class _ListeningAudioHandler extends BaseAudioHandler {
  final _commands = StreamController<ListeningControlCommand>.broadcast(
    sync: true,
  );
  final Stopwatch _sessionStopwatch = Stopwatch();
  String? _sessionId;

  /// One command for each state shown: a headset can send a press twice.
  bool _commandSent = false;

  Stream<ListeningControlCommand> get commands => _commands.stream;

  Future<void> startSession(String sessionId) async {
    _sessionId = sessionId;
    _commandSent = false;
    _sessionStopwatch
      ..reset()
      ..start();
    await _activateSession(sessionId);
    if (_sessionId != sessionId) return;
    mediaItem.add(_listeningItem(sessionId));
    _publishActive();
  }

  Future<void> showStory(StoryScript story) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    await _activateSession(sessionId);
    if (_sessionId != sessionId) return;
    mediaItem.add(
      MediaItem(
        id: story.deliveryId,
        album: 'Passing Places',
        title: story.title,
        artist: [
          story.place,
          story.source,
          if (story.year != null) story.year.toString(),
        ].join(' · '),
        isLive: true,
      ),
    );
    _publishActive();
  }

  Future<void> showListening() async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    await _activateSession(sessionId);
    if (_sessionId != sessionId) return;
    mediaItem.add(_listeningItem(sessionId));
    _publishActive();
  }

  /// The journey stays on the lock screen with a play control, and a stop
  /// that ends it. A pause the traveller chose gives the audio back to whatever
  /// was playing before; one the system imposed has already lost it.
  Future<void> showPaused({required bool releaseAudio}) async {
    final sessionId = _sessionId;
    if (sessionId == null) return;
    _commandSent = false;
    mediaItem.add(
      MediaItem(
        id: sessionId,
        album: 'Passing Places',
        title: 'Paused',
        artist: 'Passing Places',
        isLive: true,
      ),
    );
    playbackState.add(
      PlaybackState(
        controls: const [MediaControl.play, MediaControl.stop],
        processingState: AudioProcessingState.ready,
        playing: false,
        updatePosition: _sessionStopwatch.elapsed,
        androidCompactActionIndices: const [0, 1],
      ),
    );
    if (releaseAudio && _sessionId == sessionId) await _deactivateSession();
  }

  Future<void> endSession() async {
    if (_sessionId == null &&
        playbackState.value.processingState == AudioProcessingState.idle) {
      return;
    }
    _sessionId = null;
    _commandSent = false;
    _sessionStopwatch.stop();
    mediaItem.add(null);
    playbackState.add(
      PlaybackState(
        controls: const [],
        processingState: AudioProcessingState.idle,
        playing: false,
        updatePosition: _sessionStopwatch.elapsed,
      ),
    );
    await super.stop();
    if (_sessionId == null) await _deactivateSession();
  }

  @override
  Future<void> pause() async {
    _sendCommand(ListeningControlCommand.pause);
  }

  @override
  Future<void> stop() async {
    _sendCommand(ListeningControlCommand.stop);
  }

  @override
  Future<void> play() async {
    _sendCommand(ListeningControlCommand.play);
  }

  void _sendCommand(ListeningControlCommand command) {
    if (_sessionId == null || _commandSent) return;
    _commandSent = true;
    _commands.add(command);
  }

  void _publishActive() {
    _commandSent = false;
    playbackState.add(
      PlaybackState(
        // Pause only: a journey is ended from paused, here as in the app.
        controls: const [MediaControl.pause],
        processingState: AudioProcessingState.ready,
        playing: true,
        updatePosition: _sessionStopwatch.elapsed,
        speed: 1,
        androidCompactActionIndices: const [0],
      ),
    );
  }

  Future<void> _activateSession(String sessionId) async {
    final session = await AudioSession.instance;
    final activated = await session.setActive(true);
    if (_sessionId != sessionId) {
      if (activated && _sessionId == null) await _deactivateSession();
      return;
    }
    if (!activated) {
      if (_sessionId == sessionId) {
        throw StateError('The system refused the listening audio session.');
      }
    }
  }

  Future<void> _deactivateSession() async {
    final session = await AudioSession.instance;
    await session.setActive(
      false,
      avAudioSessionSetActiveOptions:
          AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation,
    );
  }

  MediaItem _listeningItem(String sessionId) {
    return MediaItem(
      id: sessionId,
      album: 'Passing Places',
      title: 'Listening for nearby stories',
      artist: 'Passing Places',
      isLive: true,
    );
  }
}

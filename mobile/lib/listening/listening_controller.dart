import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../debug/debug_run_log.dart';
import '../playback/playback_models.dart';
import 'listening_models.dart';
import 'listening_ports.dart';

class ListeningController extends ChangeNotifier {
  static const maximumInitialFixAge = Duration(seconds: 5);

  /// How long a paused journey can still be picked up. After this, Resume
  /// begins a new one; the server ends a journey left silent for as long
  /// (`ListeningSession::ABANDONED_AFTER`).
  static const resumableFor = Duration(hours: 8);

  /// How often a running journey notes that the app is still alive, which
  /// bounds what the phone can say about when it was cut short.
  static const _aliveEvery = 15;

  static const _interruptionReason = 'audio_interruption';

  /// How many of a journey's stories the phone keeps to look back at. A long
  /// drive keeps the most recent; the journey's whole record is on the website.
  static const _toldKept = 100;

  factory ListeningController({
    required LocationSource locationSource,
    required StoryService storyService,
    required SpeechEngine speechEngine,
    AudioInterruptionSource? audioInterruptionSource,
    ListeningControls? listeningControls,
    JourneyStore? journeyStore,
    DateTime Function()? clock,
    Duration decisionInterval = const Duration(seconds: 5),
  }) {
    return ListeningController._(
      locationSource,
      storyService,
      speechEngine,
      audioInterruptionSource,
      listeningControls,
      journeyStore,
      clock ?? DateTime.now,
      decisionInterval,
    );
  }

  ListeningController._(
    this._locationSource,
    this._storyService,
    this._speechEngine,
    this._audioInterruptionSource,
    this._listeningControls,
    this._journeyStore,
    this._clock,
    this._decisionInterval,
  ) : _state = ListeningState.ready(
        selectedVoice: _speechEngine.selectedVoice,
      ) {
    _speechPlaybackSubscription = _speechEngine.playbackEvents.listen(
      _handleSpeechPlaybackEvent,
    );
    _listenForControlCommands();
  }

  final LocationSource _locationSource;
  final StoryService _storyService;
  final SpeechEngine _speechEngine;
  final AudioInterruptionSource? _audioInterruptionSource;
  final ListeningControls? _listeningControls;
  final JourneyStore? _journeyStore;
  final DateTime Function() _clock;
  final Duration _decisionInterval;

  ListeningState _state;
  ListeningState get state => _state;

  Timer? _elapsedTimer;
  late final StreamSubscription<SpeechPlaybackEvent>
  _speechPlaybackSubscription;
  StreamSubscription<AudioInterruptionKind>? _audioInterruptionSubscription;
  StreamSubscription<ListeningControlCommand>? _controlSubscription;
  final Stopwatch _sessionStopwatch = Stopwatch();
  Future<void> _playbackReportOperation = Future<void>.value();
  Future<void> _sessionEventOperation = Future<void>.value();
  _ActivePlayback? _activePlayback;
  DateTime? _startedAt;
  DateTime? _lastDecisionRequestAt;
  String? _sessionId;
  int _observationSequence = 0;
  int _routeSequence = 0;
  int _generation = 0;
  int? _storyRequestedForGeneration;
  LocationObservation? _latestObservationDuringDecision;

  /// The last pause, resume or end recorded for this journey.
  int _eventSequence = 0;

  /// Time spent in pauses that have closed; the clock the traveller sees
  /// leaves it out.
  Duration _pausedFor = Duration.zero;
  DateTime? _pausedAt;
  int? _pausedElapsedMs;

  /// Session time at which the stopwatch was last started: zero for a new
  /// journey, and the time of the resume after a pause.
  int _elapsedBaseMs = 0;

  /// Which location subscription is current. A pause that keeps location
  /// running keeps its subscription too, so it cannot share the generation
  /// that invalidates story work.
  int _locationEpoch = 0;
  bool _locationActive = false;
  bool _resumeWhenInterruptionEnds = false;

  int get _sessionElapsedMs =>
      _elapsedBaseMs + _sessionStopwatch.elapsedMilliseconds;

  /// One control: it starts a journey, pauses it, and resumes it. Only [end]
  /// finishes one.
  Future<void> toggle() {
    if (_state.isRunning) return pause();
    return _state.isPaused ? resume() : start();
  }

  Future<void> start() async {
    if (_state.hasJourney) return;

    final generation = ++_generation;
    debugRunEvent('session.start', {'generation': generation});
    _startedAt = _clock();
    _elapsedBaseMs = 0;
    _sessionStopwatch
      ..reset()
      ..start();
    // Random: with nobody signed in, the id is all that names the journey to
    // the server.
    _sessionId = const Uuid().v4();
    _lastDecisionRequestAt = null;
    _observationSequence = 0;
    _routeSequence = 0;
    _eventSequence = 0;
    _pausedFor = Duration.zero;
    _pausedAt = null;
    _pausedElapsedMs = null;
    _resumeWhenInterruptionEnds = false;
    _latestObservationDuringDecision = null;
    _state = ListeningState(
      phase: ListeningPhase.findingLocation,
      isRunning: true,
      elapsed: Duration.zero,
      storiesHeard: 0,
      diagnostics: ListeningDiagnostics(
        networkStatus: 'Connecting',
        selectedVoice: _speechEngine.selectedVoice,
      ),
    );
    _saveJourney();
    await _listen(generation, resuming: false);
  }

  /// Offers again a journey that was under way when the app last closed. It
  /// comes back paused, and nothing is listened for until the traveller
  /// resumes it.
  Future<void> restore() async {
    final store = _journeyStore;
    if (store == null || _state.hasJourney) return;

    final SavedJourney? saved;
    try {
      saved = await store.load();
    } catch (error) {
      debugRunEvent('session.restore_error', {'error': error.toString()});
      return;
    }
    if (saved == null || _state.hasJourney) return;

    // A journey that was running was cut short, and the last time the app
    // knew it was alive is the closest the phone can say to when.
    final cutShort = saved.pausedAt == null;
    final pausedAt = saved.pausedAt ?? saved.lastAliveAt;
    final reason = saved.pauseReason ?? 'app_terminated';
    _generation += 1;
    _sessionId = saved.clientSessionId;
    _startedAt = saved.startedAt;
    _observationSequence = 0;
    _routeSequence = 0;
    _eventSequence = saved.eventSequence;
    _pausedFor = saved.pausedFor;
    _pausedAt = pausedAt;
    _pausedElapsedMs = math.max(
      0,
      pausedAt.difference(saved.startedAt).inMilliseconds,
    );
    _resumeWhenInterruptionEnds = false;
    _locationActive = false;
    debugRunEvent('session.restored', {
      'session_id': saved.clientSessionId,
      'cut_short': cutShort,
      'paused_for_seconds': _clock().difference(pausedAt).inSeconds,
    });
    _state = ListeningState(
      phase: ListeningPhase.paused,
      isRunning: false,
      elapsed: _listenedFor(pausedAt),
      storiesHeard: saved.storiesHeard,
      told: saved.told,
      pauseReason: reason,
      diagnostics: ListeningDiagnostics(
        networkStatus: 'Waiting',
        selectedVoice: _speechEngine.selectedVoice,
      ),
    );
    if (cutShort) {
      _recordSessionEvent(
        SessionEvent.paused,
        reason: reason,
        occurredAt: pausedAt,
        sessionElapsedMs: _pausedElapsedMs!,
      );
    }
    if (_clock().difference(pausedAt) > resumableFor) {
      await end(reason: 'abandoned');
      return;
    }
    _saveJourney();
    notifyListeners();
  }

  /// Silences the phone at once and keeps the journey: what it has told, its
  /// place on the server, and its clock. [holdLocation] keeps location running,
  /// for a pause the system imposed and is expected to lift.
  Future<void> pause({
    String reason = 'user',
    bool holdLocation = false,
  }) async {
    if (!_state.isRunning) return;

    final pausedGeneration = _generation;
    final activePlayback = _activePlayback;
    final now = _clock();
    final keepLocation = holdLocation && _locationActive;
    debugRunEvent('session.pause', {
      'generation': pausedGeneration,
      'reason': reason,
      'location_held': keepLocation,
    });
    _generation += 1;
    _storyRequestedForGeneration = null;
    _latestObservationDuringDecision = null;
    _lastDecisionRequestAt = null;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _pausedAt = now;
    _pausedElapsedMs = _sessionElapsedMs;
    if (!keepLocation) _releaseLocation();
    _state = _state.copyWith(
      phase: ListeningPhase.paused,
      isRunning: false,
      elapsed: _listenedFor(now),
      pauseReason: reason,
      holdsLocation: keepLocation,
      diagnostics: keepLocation
          ? null
          : _state.diagnostics.copyWith(locationStatus: 'Paused'),
    );
    notifyListeners();
    _recordSessionEvent(
      SessionEvent.paused,
      reason: reason,
      occurredAt: now,
      sessionElapsedMs: _pausedElapsedMs!,
    );
    _saveJourney();

    await Future.wait([
      _ignoreErrors(Future<void>.sync(_speechEngine.stop)),
      if (!keepLocation) _ignoreErrors(Future<void>.sync(_locationSource.stop)),
      _ignoreErrors(
        _listeningControls?.showPaused(releaseAudio: !holdLocation) ??
            Future<void>.value(),
      ),
    ]);
    if (activePlayback != null) {
      _finishPlayback(
        activePlayback,
        type: SpeechPlaybackEventType.cancelled,
        spokenCharacters: activePlayback.spokenCharacters,
      );
    }
    await _playbackReportOperation;
    debugRunEvent('session.paused', {'generation': pausedGeneration});
  }

  /// Continues the paused journey. The story a pause cut off is not spoken
  /// again: the next fix asks for a fresh decision.
  Future<void> resume({String reason = 'user'}) async {
    if (!_state.isPaused) return;

    final now = _clock();
    final pausedAt = _pausedAt ?? now;
    if (now.difference(pausedAt) > resumableFor) {
      await end(reason: 'abandoned');
      return start();
    }

    final generation = ++_generation;
    final elapsedMs = math.max(
      now.difference(_startedAt!).inMilliseconds,
      _pausedElapsedMs ?? 0,
    );
    debugRunEvent('session.resume', {
      'generation': generation,
      'reason': reason,
      'paused_for_seconds': now.difference(pausedAt).inSeconds,
    });
    _pausedFor += now.difference(pausedAt);
    _pausedAt = null;
    _pausedElapsedMs = null;
    _resumeWhenInterruptionEnds = false;
    _elapsedBaseMs = elapsedMs;
    _sessionStopwatch
      ..reset()
      ..start();
    _state = _state.copyWith(
      // Location held through the pause has not been lost.
      phase: _locationActive
          ? ListeningPhase.listening
          : ListeningPhase.findingLocation,
      isRunning: true,
      clearPauseReason: true,
      holdsLocation: false,
      diagnostics: _state.diagnostics.copyWith(networkStatus: 'Connecting'),
    );
    _recordSessionEvent(
      SessionEvent.resumed,
      reason: reason,
      occurredAt: now,
      sessionElapsedMs: elapsedMs,
    );
    _saveJourney();
    await _listen(generation, resuming: true);
  }

  /// What starting and resuming share: speech, the system controls, the
  /// journey's place on the server, and location.
  Future<void> _listen(int generation, {required bool resuming}) async {
    _startElapsedTimer(generation);
    _listenForAudioInterruptions();
    notifyListeners();

    try {
      await _speechEngine.prepare();
      if (!_isCurrent(generation)) return;
      debugRunEvent('session.speech_ready', {
        'generation': generation,
        'voice': _speechEngine.selectedVoice,
      });

      _updateControls(
        'controls.session_started',
        () =>
            _listeningControls?.startSession(sessionId: _sessionId!) ??
            Future<void>.value(),
      );

      final counters = await _storyService.startSession(
        clientSessionId: _sessionId!,
        startedAt: _startedAt!,
      );
      if (!_isCurrent(generation)) return;
      // A phone that was restarted has lost its counters; the server has not.
      _observationSequence = math.max(
        _observationSequence,
        counters.lastObservationSequence,
      );
      _routeSequence = math.max(_routeSequence, counters.lastTraceSequence);
      debugRunEvent('session.server_ready', {'generation': generation});

      if (_locationActive) return;
      final epoch = ++_locationEpoch;
      _locationActive = true;
      try {
        await _locationSource.start(
          onObservation: (observation) => _onObservation(observation, epoch),
          onError: (error) => _handleLocationError(error, epoch),
        );
      } catch (_) {
        // Location that never started is not held, and the next resume must
        // ask for it again.
        if (epoch == _locationEpoch) _locationActive = false;
        rethrow;
      }
      if (!_isCurrent(generation)) return;
    } on JourneyClosed catch (error) {
      if (!_isCurrent(generation)) return;
      // Only a journey being picked up again can have been closed. A new one
      // that comes back closed is a fault, and beginning another would loop.
      if (!resuming) {
        _showStartFailed(generation, error);
        return;
      }
      // The server ended this journey while it lay paused. Begin another
      // rather than leave the traveller with a button that does nothing.
      debugRunEvent('session.closed_by_server', {'generation': generation});
      await end(reason: 'closed_by_server');
      return start();
    } catch (error) {
      if (!_isCurrent(generation)) return;
      _showStartFailed(generation, error);
    }
  }

  void _showStartFailed(int generation, Object error) {
    debugRunEvent('session.start_error', {
      'generation': generation,
      'error': error.toString(),
    });

    _state = _state.copyWith(
      phase: ListeningPhase.offline,
      diagnostics: _state.diagnostics.copyWith(
        locationStatus: 'Unavailable',
        locationError: error.toString(),
      ),
    );
    notifyListeners();
  }

  void _onObservation(LocationObservation observation, int epoch) {
    if (epoch != _locationEpoch) return;
    if (_state.isRunning) {
      unawaited(_handleObservation(observation, _generation));
    } else if (_state.isPaused) {
      _handlePausedObservation(observation);
    }
  }

  /// Location held through a pause draws the traveller's position and keeps
  /// the route whole. It never asks for a story.
  void _handlePausedObservation(LocationObservation observation) {
    final sessionId = _sessionId;
    _state = _state.copyWith(
      diagnostics: _state.diagnostics.copyWith(
        lastObservation: observation,
        clearLocationError: true,
      ),
    );
    notifyListeners();
    if (sessionId == null ||
        _clock().difference(observation.measuredAt) > maximumInitialFixAge) {
      return;
    }

    _routeSequence += 1;
    unawaited(
      _recordRouteObservation(
        sessionId,
        _routeSequence,
        observation,
        _generation,
      ),
    );
  }

  void _releaseLocation() {
    _locationEpoch += 1;
    _locationActive = false;
  }

  Future<void> _handleObservation(
    LocationObservation observation,
    int generation,
  ) async {
    if (!_isCurrent(generation)) return;

    final fixAge = _clock().difference(observation.measuredAt);
    final isStale = fixAge > maximumInitialFixAge;

    _state = _state.copyWith(
      phase: !isStale && _state.phase == ListeningPhase.findingLocation
          ? ListeningPhase.listening
          : _state.phase,
      diagnostics: _state.diagnostics.copyWith(
        locationStatus: isStale ? 'Waiting for a fresh fix' : 'Active',
        selectedVoice: _speechEngine.selectedVoice,
        lastObservation: observation,
        clearLocationError: true,
      ),
    );
    final activePlayback = _activePlayback;
    if (activePlayback != null) activePlayback.position = observation;
    notifyListeners();

    if (isStale) {
      debugRunEvent('story.wait_for_fresh_fix', {
        'generation': generation,
        'fix_age_ms': fixAge.inMilliseconds,
        'maximum_fix_age_ms': maximumInitialFixAge.inMilliseconds,
      });
      return;
    }

    _routeSequence += 1;
    final routeSequence = _routeSequence;
    final sessionId = _sessionId;
    final sessionStartedAt = _startedAt;
    if (sessionId == null || sessionStartedAt == null) return;

    if (_storyRequestedForGeneration == generation) {
      _latestObservationDuringDecision = observation;
      unawaited(
        _recordRouteObservation(
          sessionId,
          routeSequence,
          observation,
          generation,
        ),
      );
      return;
    }
    final requestStartedAt = _clock();
    final lastRequestAt = _lastDecisionRequestAt;
    if (lastRequestAt != null &&
        requestStartedAt.difference(lastRequestAt) < _decisionInterval) {
      unawaited(
        _recordRouteObservation(
          sessionId,
          routeSequence,
          observation,
          generation,
        ),
      );
      return;
    }

    _storyRequestedForGeneration = generation;
    _latestObservationDuringDecision = null;
    _lastDecisionRequestAt = requestStartedAt;
    _observationSequence += 1;
    final request = StoryRequest(
      sessionId: sessionId,
      sequence: _observationSequence,
      routeSequence: routeSequence,
      sessionStartedAt: sessionStartedAt,
      observation: observation,
    );
    debugRunEvent('story.request', {
      'generation': generation,
      'session_id': sessionId,
      'sequence': request.sequence,
      'fix_measured_at': observation.measuredAt.toUtc().toIso8601String(),
      'course_deg': observation.courseDegrees,
    });

    var decisionReceived = false;
    LocationObservation? retryObservation;
    try {
      final decision = await _storyService.nextStory(request);
      final story = decision.story;
      decisionReceived = true;
      if (!_isCurrent(generation)) return;

      if (story != null &&
          !story.canPlay(
            at: _clock(),
            currentObservation: _state.diagnostics.lastObservation,
          )) {
        debugRunEvent('story.delivery_stale', {
          'generation': generation,
          'delivery_id': story.deliveryId,
        });
        _state = _state.copyWith(
          phase: ListeningPhase.listening,
          quietReason: 'delivery_expired',
          diagnostics: _state.diagnostics.copyWith(networkStatus: 'Online'),
        );
        _updateControls(
          'controls.listening',
          () => _listeningControls?.showListening() ?? Future<void>.value(),
        );
        notifyListeners();
        return;
      }

      // Every story told is kept, so the traveller can look back at more than
      // the last one. A long journey keeps the most recent of them.
      var told = _state.told;
      if (story != null) {
        told = [..._state.told, Telling.of(story, _state.elapsed)];
        if (told.length > _toldKept) {
          told = told.sublist(told.length - _toldKept);
        }
      }
      _state = _state.copyWith(
        phase: story == null
            ? ListeningPhase.listening
            : ListeningPhase.speaking,
        currentStory: story,
        told: told,
        quietReason: story == null ? decision.reason : null,
        clearQuietReason: story != null,
        diagnostics: _state.diagnostics.copyWith(
          networkStatus: 'Online',
          deliveryId: story?.deliveryId,
        ),
      );
      notifyListeners();
      if (story == null) {
        debugRunEvent('story.none', {'generation': generation});
        return;
      }

      debugRunEvent('story.selected', {
        'generation': generation,
        'delivery_id': story.deliveryId,
        'title': story.title,
        'characters': story.transcript.length,
      });
      _updateControls(
        'controls.story',
        () => _listeningControls?.showStory(story) ?? Future<void>.value(),
      );

      final playback = _ActivePlayback(
        sessionId: story.sessionId ?? sessionId,
        deliveryId: story.deliveryId,
        transcriptCharacters: story.transcript.length,
        position: _state.diagnostics.lastObservation ?? observation,
        speech: _speechEngine.metadata,
      );
      _activePlayback = playback;
      await _storyService.preparePlayback(
        PlaybackAttempt(
          sessionId: playback.sessionId,
          deliveryId: playback.deliveryId,
          preparedAt: _clock(),
          sessionElapsedMs: _sessionElapsedMs,
          position: playback.position,
          speech: playback.speech,
        ),
      );
      if (!_isCurrent(generation)) return;

      await _speechEngine.speak(story.transcript, recording: story.recording);
      if (!_isCurrent(generation)) return;
      _finishPlayback(
        playback,
        type: SpeechPlaybackEventType.completed,
        spokenCharacters: story.transcript.length,
      );
      await _playbackReportOperation;
      debugRunEvent('story.speech_completed', {
        'generation': generation,
        'delivery_id': story.deliveryId,
      });

      _state = _state.copyWith(
        phase: ListeningPhase.listening,
        storiesHeard: _state.storiesHeard + 1,
      );
      _saveJourney();
      _updateControls(
        'controls.listening',
        () => _listeningControls?.showListening() ?? Future<void>.value(),
      );
      notifyListeners();
    } catch (error) {
      if (!_isCurrent(generation)) return;
      if (error is JourneyClosed) {
        unawaited(end(reason: 'closed_by_server'));
        return;
      }
      if (!decisionReceived) {
        retryObservation = _latestObservationDuringDecision;
      }
      final playback = _activePlayback;
      if (playback != null) {
        _finishPlayback(
          playback,
          type: SpeechPlaybackEventType.failed,
          spokenCharacters: playback.spokenCharacters,
          errorCode: 'speech_failed',
          errorMessage: error.toString(),
        );
        await _playbackReportOperation;
      }
      debugRunEvent('story.error', {
        'generation': generation,
        'error': error.toString(),
      });

      _state = _state.copyWith(
        phase: ListeningPhase.offline,
        diagnostics: _state.diagnostics.copyWith(networkStatus: 'Unavailable'),
      );
      _updateControls(
        'controls.listening',
        () => _listeningControls?.showListening() ?? Future<void>.value(),
      );
      notifyListeners();
    } finally {
      if (_storyRequestedForGeneration == generation) {
        _storyRequestedForGeneration = null;
        _latestObservationDuringDecision = null;
        final observation = retryObservation;
        if (observation != null && _isCurrent(generation)) {
          debugRunEvent('story.retry_latest_fix', {
            'generation': generation,
            'measured_at': observation.measuredAt.toUtc().toIso8601String(),
          });
          unawaited(_handleObservation(observation, generation));
        }
      }
    }
  }

  Future<void> _recordRouteObservation(
    String sessionId,
    int sequence,
    LocationObservation observation,
    int generation,
  ) async {
    try {
      await _storyService.recordRouteObservation(
        sessionId: sessionId,
        sequence: sequence,
        observation: observation,
      );
      debugRunEvent('route.recorded', {
        'generation': generation,
        'sequence': sequence,
      });
    } catch (error) {
      debugRunEvent('route.record_error', {
        'generation': generation,
        'sequence': sequence,
        'error': error.toString(),
      });
    }
  }

  void _handleLocationError(Object error, int epoch) {
    if (epoch != _locationEpoch || !_state.isRunning) return;
    debugRunEvent('session.location_error', {
      'generation': _generation,
      'error': error.toString(),
    });

    _state = _state.copyWith(
      phase: _state.diagnostics.lastObservation == null
          ? ListeningPhase.offline
          : _state.phase,
      diagnostics: _state.diagnostics.copyWith(
        locationStatus: 'Unavailable',
        locationError: error.toString(),
      ),
    );
    notifyListeners();
  }

  /// Listens for the life of the journey, through its pauses: the end of an
  /// interruption arrives while it is paused.
  void _listenForAudioInterruptions() {
    final source = _audioInterruptionSource;
    if (source == null || _audioInterruptionSubscription != null) return;

    _audioInterruptionSubscription = source.interruptions.listen(
      _handleAudioInterruption,
      onError: (Object error) {
        debugRunEvent('session.audio_interruption_error', {
          'error': error.toString(),
        });
      },
    );
  }

  void _handleAudioInterruption(AudioInterruptionKind kind) {
    if (!_state.hasJourney) return;
    debugRunEvent('session.audio_interrupted', {
      'generation': _generation,
      'kind': kind.name,
      'running': _state.isRunning,
    });

    switch (kind) {
      case AudioInterruptionKind.duck:
        // Another app speaking over this one for a moment is not a pause.
        return;
      case AudioInterruptionKind.pause:
      case AudioInterruptionKind.unknown:
        if (!_state.isRunning) return;
        // A call or Siri. Location stays on, which keeps the app alive to
        // hear the interruption end, and keeps the route whole.
        _resumeWhenInterruptionEnds = true;
        unawaited(pause(reason: _interruptionReason, holdLocation: true));
      case AudioInterruptionKind.outputDisconnected:
        // Never carry on through the phone's speaker unasked.
        if (_state.isRunning) {
          unawaited(pause(reason: 'audio_output_disconnected'));
        }
      case AudioInterruptionKind.endedResume:
        if (!_state.isPaused || !_resumeWhenInterruptionEnds) return;
        unawaited(resume(reason: 'interruption_ended'));
      case AudioInterruptionKind.endedStay:
        if (!_state.isPaused || !_resumeWhenInterruptionEnds) return;
        // Something else has the audio now, so nothing will resume this. It
        // becomes an ordinary pause, and an ordinary pause holds no location.
        _resumeWhenInterruptionEnds = false;
        if (_locationActive) {
          _releaseLocation();
          unawaited(_ignoreErrors(Future<void>.sync(_locationSource.stop)));
          _state = _state.copyWith(
            holdsLocation: false,
            diagnostics: _state.diagnostics.copyWith(locationStatus: 'Paused'),
          );
          notifyListeners();
        }
    }
  }

  void _listenForControlCommands() {
    final controls = _listeningControls;
    if (controls == null) return;

    _controlSubscription = controls.commands.listen(
      (command) {
        if (!_state.hasJourney) return;
        debugRunEvent('session.system_control', {'command': command.name});
        final reason = 'system_${command.name}';
        unawaited(switch (command) {
          ListeningControlCommand.pause => pause(reason: reason),
          ListeningControlCommand.play => resume(reason: reason),
          ListeningControlCommand.stop => end(reason: reason),
        });
      },
      onError: (Object error) {
        debugRunEvent('session.system_control_error', {
          'error': error.toString(),
        });
      },
    );
  }

  void _updateControls(String event, Future<void> Function() operation) {
    unawaited(
      operation().catchError((Object error) {
        debugRunEvent(event, {'error': error.toString()});
      }),
    );
  }

  void _handleSpeechPlaybackEvent(SpeechPlaybackEvent event) {
    final playback = _activePlayback;
    if (playback == null || playback.terminal) return;

    switch (event.type) {
      case SpeechPlaybackEventType.started:
        _startPlayback(playback);
      case SpeechPlaybackEventType.progress:
        playback.spokenCharacters = event.spokenCharacters.clamp(
          playback.spokenCharacters,
          playback.transcriptCharacters,
        );
      case SpeechPlaybackEventType.completed:
      case SpeechPlaybackEventType.cancelled:
      case SpeechPlaybackEventType.failed:
        _finishPlayback(
          playback,
          type: event.type,
          spokenCharacters: event.spokenCharacters,
          errorCode: event.errorCode,
          errorMessage: event.errorMessage,
        );
    }
  }

  void _startPlayback(_ActivePlayback playback) {
    if (playback.started || playback.terminal) return;
    playback.started = true;
    playback.playbackStopwatch
      ..reset()
      ..start();
    _queuePlaybackReport(
      PlaybackReport(
        sessionId: playback.sessionId,
        deliveryId: playback.deliveryId,
        clientEventId: const Uuid().v4(),
        sequence: 1,
        eventType: 'started',
        occurredAt: _clock(),
        sessionElapsedMs: _sessionElapsedMs,
        playbackElapsedMs: 0,
        spokenCharacters: 0,
        position: playback.position,
        speech: playback.speech,
      ),
    );
  }

  void _finishPlayback(
    _ActivePlayback playback, {
    required SpeechPlaybackEventType type,
    required int spokenCharacters,
    String? errorCode,
    String? errorMessage,
  }) {
    if (playback.terminal) return;
    if (type == SpeechPlaybackEventType.completed && !playback.started) {
      _startPlayback(playback);
    }

    playback.terminal = true;
    playback.playbackStopwatch.stop();
    playback.spokenCharacters = spokenCharacters.clamp(
      playback.spokenCharacters,
      playback.transcriptCharacters,
    );
    final eventType = switch (type) {
      SpeechPlaybackEventType.completed => 'completed',
      SpeechPlaybackEventType.cancelled => 'interrupted',
      SpeechPlaybackEventType.failed => 'failed',
      SpeechPlaybackEventType.started || SpeechPlaybackEventType.progress =>
        throw StateError('A non-terminal playback event cannot finish speech.'),
    };
    _queuePlaybackReport(
      PlaybackReport(
        sessionId: playback.sessionId,
        deliveryId: playback.deliveryId,
        clientEventId: const Uuid().v4(),
        sequence: playback.started ? 2 : 1,
        eventType: eventType,
        occurredAt: _clock(),
        sessionElapsedMs: _sessionElapsedMs,
        playbackElapsedMs: playback.playbackStopwatch.elapsedMilliseconds,
        spokenCharacters: playback.spokenCharacters,
        position: playback.position,
        speech: playback.speech,
        errorCode: errorCode,
        errorMessage: errorMessage,
      ),
    );
    if (identical(_activePlayback, playback)) _activePlayback = null;
  }

  void _queuePlaybackReport(PlaybackReport report) {
    _playbackReportOperation = _playbackReportOperation
        .then((_) => _storyService.recordPlaybackEvent(report))
        .catchError((Object error) {
          debugRunEvent('playback.queue_error', {
            'delivery_id': report.deliveryId,
            'event_type': report.eventType,
            'error': error.toString(),
          });
        });
  }

  void _recordSessionEvent(
    String eventType, {
    required String reason,
    required DateTime occurredAt,
    required int sessionElapsedMs,
  }) {
    final sessionId = _sessionId;
    if (sessionId == null) return;

    _eventSequence += 1;
    final event = SessionEvent(
      clientSessionId: sessionId,
      clientEventId: const Uuid().v4(),
      sequence: _eventSequence,
      eventType: eventType,
      reason: reason,
      occurredAt: occurredAt,
      sessionElapsedMs: sessionElapsedMs,
    );
    // In order, and never awaited by a pause or an end: the record follows
    // the traveller, it does not hold them up.
    _sessionEventOperation = _sessionEventOperation
        .then((_) => _storyService.recordSessionEvent(event))
        .catchError((Object error) {
          debugRunEvent('session.event_queue_error', {
            'event_type': eventType,
            'error': error.toString(),
          });
        });
  }

  void _saveJourney() {
    final store = _journeyStore;
    final sessionId = _sessionId;
    final startedAt = _startedAt;
    if (store == null || sessionId == null || startedAt == null) return;

    unawaited(
      store
          .save(
            SavedJourney(
              clientSessionId: sessionId,
              startedAt: startedAt,
              storiesHeard: _state.storiesHeard,
              told: _state.told,
              eventSequence: _eventSequence,
              pausedFor: _pausedFor,
              lastAliveAt: _clock(),
              pausedAt: _pausedAt,
              pauseReason: _state.pauseReason,
            ),
          )
          .catchError((Object error) {
            debugRunEvent('session.save_error', {'error': error.toString()});
          }),
    );
  }

  /// Time spent listening up to [at], which leaves out every closed pause.
  Duration _listenedFor(DateTime at) {
    final startedAt = _startedAt;
    if (startedAt == null) return Duration.zero;

    final listened = at.difference(startedAt) - _pausedFor;
    return listened.isNegative ? Duration.zero : listened;
  }

  /// Finishes the journey, from running or from paused. Nothing else does.
  Future<void> end({String reason = 'user'}) async {
    if (!_state.hasJourney) return;

    final stoppedGeneration = _generation;
    final activePlayback = _activePlayback;
    final now = _clock();
    debugRunEvent('session.stop', {
      'generation': stoppedGeneration,
      'stories_heard': _state.storiesHeard,
      'elapsed_seconds': _state.elapsed.inSeconds,
      'reason': reason,
    });
    _recordSessionEvent(
      SessionEvent.ended,
      reason: reason,
      occurredAt: now,
      sessionElapsedMs: _state.isPaused
          ? math.max(
              now.difference(_startedAt!).inMilliseconds,
              _pausedElapsedMs ?? 0,
            )
          : _sessionElapsedMs,
    );
    unawaited(
      _journeyStore?.clear().catchError((Object error) {
        debugRunEvent('session.save_error', {'error': error.toString()});
      }),
    );
    _generation += 1;
    _releaseLocation();
    _resumeWhenInterruptionEnds = false;
    _pausedAt = null;
    _pausedElapsedMs = null;
    _pausedFor = Duration.zero;
    _eventSequence = 0;
    _storyRequestedForGeneration = null;
    _latestObservationDuringDecision = null;
    _lastDecisionRequestAt = null;
    _sessionId = null;
    _observationSequence = 0;
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    final audioInterruptionSubscription = _audioInterruptionSubscription;
    _audioInterruptionSubscription = null;
    _startedAt = null;
    _sessionStopwatch.stop();
    _state = ListeningState.ready(selectedVoice: _speechEngine.selectedVoice);
    notifyListeners();

    final stopControls =
        _listeningControls?.stopSession() ?? Future<void>.value();
    final speechStop = _ignoreErrors(Future<void>.sync(_speechEngine.stop));
    final locationStop = _ignoreErrors(Future<void>.sync(_locationSource.stop));
    // After the end has been kept, so that closing the journey on the server
    // can carry it.
    final finishSession = _ignoreErrors(
      _sessionEventOperation.then(
        (_) => _storyService.finishSession(reason: reason),
      ),
    );
    await Future.wait([
      if (audioInterruptionSubscription != null)
        audioInterruptionSubscription.cancel(),
      speechStop,
      locationStop,
      finishSession,
      _ignoreErrors(stopControls),
    ]);
    if (activePlayback != null) {
      _finishPlayback(
        activePlayback,
        type: SpeechPlaybackEventType.cancelled,
        spokenCharacters: activePlayback.spokenCharacters,
      );
    }
    await _playbackReportOperation;
    debugRunEvent('session.stopped', {'generation': stoppedGeneration});
  }

  void _startElapsedTimer(int generation) {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isCurrent(generation) || _startedAt == null) return;

      _state = _state.copyWith(elapsed: _listenedFor(_clock()));
      if (timer.tick % _aliveEvery == 0) _saveJourney();
      notifyListeners();
    });
  }

  bool _isCurrent(int generation) {
    return _state.isRunning && generation == _generation;
  }

  Future<void> _ignoreErrors(Future<void> work) async {
    try {
      await work;
    } catch (_) {
      // Stop remains authoritative when a platform adapter is already gone.
    }
  }

  /// Closing the app does not end the journey. It is saved, and offered again
  /// when the app next opens.
  @override
  void dispose() {
    _generation += 1;
    _releaseLocation();
    _elapsedTimer?.cancel();
    _sessionStopwatch.stop();
    unawaited(_audioInterruptionSubscription?.cancel());
    unawaited(_controlSubscription?.cancel());
    unawaited(_listeningControls?.stopSession());
    unawaited(_speechPlaybackSubscription.cancel());
    final activePlayback = _activePlayback;
    if (activePlayback != null) {
      _finishPlayback(
        activePlayback,
        type: SpeechPlaybackEventType.cancelled,
        spokenCharacters: activePlayback.spokenCharacters,
      );
    }
    unawaited(_ignoreErrors(Future<void>.sync(_speechEngine.stop)));
    unawaited(_ignoreErrors(Future<void>.sync(_locationSource.stop)));
    super.dispose();
  }
}

class _ActivePlayback {
  _ActivePlayback({
    required this.sessionId,
    required this.deliveryId,
    required this.transcriptCharacters,
    required this.position,
    required this.speech,
  });

  final String sessionId;
  final String deliveryId;
  final int transcriptCharacters;
  LocationObservation position;
  final SpeechMetadata speech;
  final Stopwatch playbackStopwatch = Stopwatch();
  int spokenCharacters = 0;
  bool started = false;
  bool terminal = false;
}

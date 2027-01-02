import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../debug/debug_run_log.dart';
import '../listening/listening_models.dart';
import '../listening/listening_ports.dart';
import '../playback/playback_models.dart';

enum SpeechPlaybackState {
  idle,
  preparing,
  speaking,
  paused,
  completed,
  cancelled,
  error,
}

extension SpeechPlaybackStateLabel on SpeechPlaybackState {
  String get label => switch (this) {
    SpeechPlaybackState.idle => 'Ready',
    SpeechPlaybackState.preparing => 'Preparing',
    SpeechPlaybackState.speaking => 'Speaking',
    SpeechPlaybackState.paused => 'Paused',
    SpeechPlaybackState.completed => 'Completed',
    SpeechPlaybackState.cancelled => 'Stopped',
    SpeechPlaybackState.error => 'Error',
  };
}

class SpeechVoice {
  const SpeechVoice({
    required this.id,
    required this.name,
    required this.locale,
    required this.settings,
    this.identifier,
    this.quality,
    this.networkRequired = false,
  });

  final String id;
  final String name;
  final String locale;
  final String? identifier;
  final String? quality;
  final bool networkRequired;
  final Map<String, String> settings;

  String get label => '$name · $locale';

  factory SpeechVoice.fromMap(Map<dynamic, dynamic> source) {
    final name = source['name']?.toString() ?? 'Unnamed voice';
    final locale = source['locale']?.toString() ?? 'Unknown locale';
    final identifier = source['identifier']?.toString();
    final networkValue = source['network_required'];
    final networkRequired = networkValue == true || networkValue == 'true';
    final id = identifier?.isNotEmpty == true ? identifier! : '$locale::$name';

    return SpeechVoice(
      id: id,
      name: name,
      locale: locale,
      identifier: identifier,
      quality: source['quality']?.toString(),
      networkRequired: networkRequired,
      settings: identifier?.isNotEmpty == true
          ? {'identifier': identifier!}
          : {'name': name, 'locale': locale},
    );
  }
}

class SystemSpeechEngine extends ChangeNotifier implements SpeechEngine {
  SystemSpeechEngine({FlutterTts? flutterTts, this.appVersion = 'unknown'})
    : _flutterTts = flutterTts ?? FlutterTts() {
    _flutterTts.setStartHandler(_onStarted);
    _flutterTts.setCompletionHandler(_onCompleted);
    _flutterTts.setCancelHandler(_onCancelled);
    _flutterTts.setPauseHandler(_onPaused);
    _flutterTts.setContinueHandler(_onContinued);
    _flutterTts.setProgressHandler(_onProgress);
    _flutterTts.setErrorHandler(_onError);
  }

  static const double defaultRate = 0.48;

  final FlutterTts _flutterTts;
  final String appVersion;
  final _playbackEvents = StreamController<SpeechPlaybackEvent>.broadcast(
    sync: true,
  );
  Future<void>? _preparing;
  Completer<void>? _utterance;
  bool _isPrepared = false;
  int _spokenCharacters = 0;
  int _utteranceCharacters = 0;
  bool _terminalEventEmitted = false;

  List<SpeechVoice> _voices = const [];
  List<SpeechVoice> get voices => List.unmodifiable(_voices);

  SpeechVoice? _voice;
  SpeechVoice? get voice => _voice;

  SpeechPlaybackState _playbackState = SpeechPlaybackState.idle;
  SpeechPlaybackState get playbackState => _playbackState;

  String? _currentWord;
  String? get currentWord => _currentWord;

  String? _lastError;
  String? get lastError => _lastError;

  double _rate = defaultRate;
  double get rate => _rate;

  bool get canStop => _utterance != null;

  @override
  String get selectedVoice => _voice?.label ?? 'System default';

  @override
  SpeechMetadata get metadata {
    final selected = _voice;
    if (selected == null) {
      throw StateError('The speech engine has not selected a voice.');
    }
    return SpeechMetadata(
      engine: Platform.isIOS
          ? 'com.apple.avfoundation.avspeechsynthesizer'
          : 'android.speech.tts',
      voiceIdentifier: selected.identifier ?? selected.id,
      voiceName: selected.name,
      voiceLocale: selected.locale,
      rate: _rate,
      platform: Platform.isIOS ? 'iOS' : 'Android',
      platformVersion: Platform.operatingSystemVersion,
      appVersion: appVersion,
    );
  }

  @override
  Stream<SpeechPlaybackEvent> get playbackEvents => _playbackEvents.stream;

  @override
  Future<void> prepare() async {
    if (_isPrepared) return;

    final activePreparation = _preparing;
    if (activePreparation != null) return activePreparation;

    final preparation = _prepare();
    _preparing = preparation;
    try {
      await preparation;
    } finally {
      if (identical(_preparing, preparation)) _preparing = null;
    }
  }

  Future<void> _prepare() async {
    _lastError = null;
    _setState(SpeechPlaybackState.preparing);
    try {
      if (Platform.isIOS) {
        await _flutterTts.setSharedInstance(true);
        await _flutterTts.autoStopSharedSession(true);
        await _flutterTts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          const [
            IosTextToSpeechAudioCategoryOptions.duckOthers,
            IosTextToSpeechAudioCategoryOptions
                .interruptSpokenAudioAndMixWithOthers,
          ],
          IosTextToSpeechAudioMode.voicePrompt,
        );
      }

      await _flutterTts.setVolume(1);
      await _flutterTts.setPitch(1);
      await _flutterTts.setSpeechRate(_rate);
      await _loadVoices();

      final preferredVoice = _preferredVoice(_voices);
      if (preferredVoice == null) {
        throw StateError('No offline English system voice is available.');
      }
      await _applyVoice(preferredVoice);

      _isPrepared = true;
      debugRunEvent('speech.prepared', {
        'voice': preferredVoice.label,
        'identifier': preferredVoice.identifier,
        'quality': preferredVoice.quality,
        'rate': _rate,
        'offline': !preferredVoice.networkRequired,
      });
      _setState(SpeechPlaybackState.idle);
    } catch (error) {
      _lastError = error.toString();
      _setState(SpeechPlaybackState.error);
      rethrow;
    }
  }

  Future<void> refreshVoices() async {
    await prepare();
    await _loadVoices();
    notifyListeners();
  }

  Future<void> _loadVoices() async {
    final result = await _flutterTts.getVoices;
    final allVoices = result is List
        ? result
              .whereType<Map<dynamic, dynamic>>()
              .map(SpeechVoice.fromMap)
              .where((voice) => voice.locale.toLowerCase().startsWith('en'))
              .toList()
        : <SpeechVoice>[];

    allVoices.sort((left, right) {
      final score = _voiceScore(right).compareTo(_voiceScore(left));
      if (score != 0) return score;
      return left.label.compareTo(right.label);
    });
    _voices = List.unmodifiable(allVoices);
  }

  SpeechVoice? _preferredVoice(List<SpeechVoice> voices) {
    for (final voice in voices) {
      if (!voice.networkRequired) return voice;
    }
    return null;
  }

  int _voiceScore(SpeechVoice voice) {
    final locale = voice.locale.toLowerCase();
    var score = switch (locale) {
      'en-ie' => 100,
      'en-gb' => 80,
      'en-au' => 70,
      'en-nz' => 65,
      'en-us' => 60,
      _ => 40,
    };
    if (voice.networkRequired) score -= 1000;
    final quality = voice.quality?.toLowerCase() ?? '';
    if (quality.contains('premium')) score += 20;
    if (quality.contains('enhanced')) score += 10;
    score += int.tryParse(quality) ?? 0;
    return score;
  }

  Future<void> selectVoice(SpeechVoice voice) async {
    await prepare();
    if (voice.networkRequired) {
      throw StateError('Passing Places requires an offline voice.');
    }
    await _applyVoice(voice);
    notifyListeners();
  }

  Future<void> _applyVoice(SpeechVoice voice) async {
    final result = await _flutterTts.setVoice(voice.settings);
    if (result != 1) throw StateError('The system rejected ${voice.label}.');
    _voice = voice;
  }

  Future<void> setRate(double value) async {
    await prepare();
    final boundedValue = value.clamp(0.3, 0.7);
    final result = await _flutterTts.setSpeechRate(boundedValue);
    if (result != 1) throw StateError('The system rejected the speech rate.');
    _rate = boundedValue;
    notifyListeners();
  }

  @override
  Future<void> speak(String text, {StoryRecording? recording}) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) throw ArgumentError.value(text, 'text', 'is empty');

    await prepare();
    if (_utterance != null) await stop();

    final utterance = Completer<void>();
    _utterance = utterance;
    _currentWord = null;
    _lastError = null;
    _spokenCharacters = 0;
    _utteranceCharacters = cleanText.length;
    _terminalEventEmitted = false;
    _setState(SpeechPlaybackState.preparing);
    debugRunEvent('speech.requested', {
      'voice': selectedVoice,
      'rate': _rate,
      'characters': cleanText.length,
    });

    try {
      final result = await _flutterTts.speak(cleanText);
      if (result != 1) throw StateError('The system did not start speaking.');
      await utterance.future;
    } catch (error, stackTrace) {
      _emitTerminal(
        SpeechPlaybackEventType.failed,
        errorCode: 'tts_error',
        errorMessage: error.toString(),
      );
      _finishUtterance(
        SpeechPlaybackState.error,
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    if (!_isPrepared && _utterance == null) return;

    try {
      await _flutterTts.stop();
    } finally {
      _emitTerminal(SpeechPlaybackEventType.cancelled);
      _finishUtterance(SpeechPlaybackState.cancelled);
    }
  }

  void _onStarted() {
    if (_utterance != null) {
      debugRunEvent('speech.started', {'voice': selectedVoice, 'rate': _rate});
      _playbackEvents.add(
        const SpeechPlaybackEvent(
          type: SpeechPlaybackEventType.started,
          spokenCharacters: 0,
        ),
      );
      _setState(SpeechPlaybackState.speaking);
    }
  }

  void _onCompleted() {
    if (_utterance != null) {
      debugRunEvent('speech.completed');
      _spokenCharacters = _utteranceCharacters;
      _emitTerminal(SpeechPlaybackEventType.completed);
      _finishUtterance(SpeechPlaybackState.completed);
    }
  }

  void _onCancelled() {
    if (_utterance != null) {
      debugRunEvent('speech.cancelled');
      _emitTerminal(SpeechPlaybackEventType.cancelled);
      _finishUtterance(SpeechPlaybackState.cancelled);
    }
  }

  void _onPaused() {
    if (_utterance != null) {
      debugRunEvent('speech.paused');
      _setState(SpeechPlaybackState.paused);
    }
  }

  void _onContinued() {
    if (_utterance != null) {
      debugRunEvent('speech.continued');
      _setState(SpeechPlaybackState.speaking);
    }
  }

  void _onProgress(String text, int start, int end, String word) {
    if (_utterance == null) return;
    _currentWord = word;
    _spokenCharacters = end.clamp(_spokenCharacters, _utteranceCharacters);
    _playbackEvents.add(
      SpeechPlaybackEvent(
        type: SpeechPlaybackEventType.progress,
        spokenCharacters: _spokenCharacters,
      ),
    );
    notifyListeners();
  }

  void _onError(dynamic message) {
    if (_utterance == null) return;
    final error = StateError(message?.toString() ?? 'Unknown speech error');
    _lastError = error.message;
    debugRunEvent('speech.error', {'error': error.message});
    _emitTerminal(
      SpeechPlaybackEventType.failed,
      errorCode: 'tts_error',
      errorMessage: error.message,
    );
    _finishUtterance(SpeechPlaybackState.error, error: error);
  }

  void _emitTerminal(
    SpeechPlaybackEventType type, {
    String? errorCode,
    String? errorMessage,
  }) {
    if (_utterance == null || _terminalEventEmitted) return;
    _terminalEventEmitted = true;
    _playbackEvents.add(
      SpeechPlaybackEvent(
        type: type,
        spokenCharacters: _spokenCharacters,
        errorCode: errorCode,
        errorMessage: errorMessage,
      ),
    );
  }

  void _setState(SpeechPlaybackState state) {
    _playbackState = state;
    notifyListeners();
  }

  void _finishUtterance(
    SpeechPlaybackState state, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    final utterance = _utterance;
    _utterance = null;
    _setState(state);

    if (utterance == null || utterance.isCompleted) return;
    if (error == null) {
      utterance.complete();
    } else {
      utterance.completeError(error, stackTrace);
    }
  }
}

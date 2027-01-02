import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../debug/debug_run_log.dart';
import '../listening/listening_models.dart';
import '../listening/listening_ports.dart';

/// The journey, told by the server (the Rails app at the repository root,
/// `Api::V1::JourneysController`): start or pick up a journey by the phone's
/// own random id, report each fix and be told a story or why the road is quiet,
/// and finish. Nobody signs in: what the server tells is what its public pages
/// show, and it keeps no record of where the phone has been. Pauses, resumes
/// and playback are not sent; the server has nowhere to keep them yet.
class HttpListeningService extends StoryService {
  HttpListeningService({
    required Uri baseUrl,
    http.Client? client,
    DateTime Function()? clock,
    this.requestTimeout = const Duration(seconds: 15),
  }) : _baseUrl = baseUrl.toString().replaceFirst(RegExp(r'/$'), ''),
       _client = client ?? http.Client(),
       _clock = clock ?? DateTime.now;

  final String _baseUrl;
  final http.Client _client;
  final DateTime Function() _clock;
  final Duration requestTimeout;
  final Set<String> _seenStoryIds = {};

  Future<SessionCounters>? _startOperation;
  Future<void>? _finishOperation;
  String? _journeyId;
  DateTime? _startedAt;
  bool _finishRequested = false;
  bool _finishSent = false;

  @override
  Future<SessionCounters> startSession({
    required String clientSessionId,
    required DateTime startedAt,
  }) async {
    final finishing = _finishOperation;
    if (finishing != null) {
      try {
        await finishing;
      } catch (_) {
        // A new journey can start even if finishing the last one failed.
      }
    }

    final existing = _startOperation;
    if (existing != null) {
      if (_journeyId != clientSessionId || _startedAt != startedAt) {
        throw const ListeningApiException('A different journey is under way.');
      }
      try {
        return await existing;
      } on JourneyClosed {
        rethrow;
      } catch (_) {
        // The start never reached the server. Asking again is safe: the same
        // id and start time name the same journey.
        if (!identical(_startOperation, existing)) rethrow;
      }
    }

    _journeyId = clientSessionId;
    _startedAt = startedAt;
    _finishRequested = false;
    _finishSent = false;
    _seenStoryIds.clear();
    final operation = _start(clientSessionId, startedAt);
    _startOperation = operation;
    return operation;
  }

  Future<SessionCounters> _start(String journeyId, DateTime startedAt) async {
    final endpoint = _uri('/api/v1/journeys');
    debugRunEvent('network.session_start', {
      'client_session_id': journeyId,
      'endpoint': endpoint.toString(),
    });
    final response = await _post(
      endpoint,
      body: {
        'id': journeyId,
        'started_at': startedAt.toUtc().toIso8601String(),
      },
    );
    final payload = _payload(response, operation: 'start the journey');
    if (_string(payload, 'id', context: 'journey') != journeyId) {
      throw const ListeningApiException('The API returned another journey.');
    }
    final status = _string(payload, 'status', context: 'journey');
    // Finished by an earlier End that the phone did not hear back from.
    if (status == 'finished') throw const JourneyClosed();
    if (status != 'active') {
      throw const ListeningApiException(
        'The API returned a journey that is not active.',
      );
    }
    debugRunEvent('network.session_started', {'session_id': journeyId});
    final sequence = payload['last_sequence'];
    return SessionCounters(
      lastObservationSequence: sequence is int ? sequence : 0,
    );
  }

  @override
  Future<StoryDecision> nextStory(StoryRequest request) async {
    final startOperation = _startOperation;
    final journeyId = _journeyId;
    if (startOperation == null ||
        journeyId == null ||
        request.sessionId != journeyId) {
      throw const ListeningApiException('The journey has not been started.');
    }
    await startOperation;
    if (_finishRequested) return const StoryDecision.wait('finishing');

    final endpoint = _uri(
      '/api/v1/journeys/${Uri.encodeComponent(journeyId)}/observations',
    );
    debugRunEvent('network.decision_request', {
      'session_id': journeyId,
      'sequence': request.sequence,
    });
    final observation = request.observation;
    final response = await _post(
      endpoint,
      body: {
        'sequence': request.sequence,
        'observation': {
          'measured_at': observation.measuredAt.toUtc().toIso8601String(),
          'latitude': observation.latitude,
          'longitude': observation.longitude,
          'accuracy_m': observation.accuracyMeters,
          'speed_mps': observation.speedMetersPerSecond,
          'course_deg': observation.courseDegrees,
        },
      },
    );
    if (response.statusCode == 409 &&
        response.body.contains('journey_finished')) {
      throw const JourneyClosed();
    }
    final payload = _payload(response, operation: 'ask for a story');
    if (_string(payload, 'journey_id', context: 'decision') != journeyId) {
      throw const ListeningApiException(
        'The API answered for another journey.',
      );
    }
    final action = _string(payload, 'action', context: 'decision');
    debugRunEvent('network.decision_response', {
      'session_id': journeyId,
      'sequence': request.sequence,
      'action': action,
      'reason': payload['reason'],
    });

    // The server says why it is quiet, and the traveller is told in words.
    if (action == 'wait') {
      final reason = payload['reason'];
      return StoryDecision.wait(reason is String ? reason : null);
    }
    if (action != 'play') {
      throw ListeningApiException('Unknown API action: $action.');
    }
    if (_int(payload, 'sequence', context: 'decision') != request.sequence) {
      throw const ListeningApiException(
        'The API told a story for another position.',
      );
    }
    final value = payload['story'];
    if (value is! Map<String, dynamic>) {
      throw const ListeningApiException('The API told a story but sent none.');
    }
    final expiresAt = _dateTime(value, 'expires_at');
    if (!_clock().isBefore(expiresAt)) {
      throw const ListeningApiException('The story has expired.');
    }

    final id = _string(value, 'id', context: 'story');
    final story = StoryScript(
      sessionId: journeyId,
      deliveryId: id,
      snapshotId: _int(value, 'story_id', context: 'story'),
      title: _string(value, 'title', context: 'story'),
      place: _string(value, 'place', context: 'story'),
      source: _string(value, 'source', context: 'story'),
      year: _optionalInt(value['year'], key: 'year'),
      about: StoryContext.parse(value),
      transcript: _string(value, 'text', context: 'story'),
      recording: StoryRecording.tryParse(
        value['recording'],
        server: Uri.parse(_baseUrl),
      ),
      location: StoryLocation.tryParse(value['location']),
      placing: StoryPlacing.tryParse(value['placing']),
      textSha: _string(value, 'text_sha', context: 'story'),
      policyVersion: _string(value, 'version', context: 'story'),
      issuedAt: _dateTime(value, 'issued_at'),
      expiresAt: expiresAt,
      maximumMovementMeters: _number(value, 'maximum_movement_m').toDouble(),
      distanceMeters: _number(value, 'distance_m').toDouble(),
      issuedLatitude: observation.latitude,
      issuedLongitude: observation.longitude,
    );
    if (!_seenStoryIds.add(id)) {
      debugRunEvent('network.delivery_duplicate', {'delivery_id': id});
      return const StoryDecision.wait('delivery_already_handled');
    }
    return StoryDecision.play(story);
  }

  @override
  Future<void> finishSession({required String reason}) {
    final existing = _finishOperation;
    if (existing != null) return existing;

    final startOperation = _startOperation;
    if (startOperation == null || _finishSent) return Future<void>.value();

    _finishRequested = true;
    late final Future<void> operation;
    operation = _finish(startOperation, reason).whenComplete(() {
      if (identical(_finishOperation, operation)) _finishOperation = null;
    });
    _finishOperation = operation;
    return operation;
  }

  Future<void> _finish(Future<void> startOperation, String reason) async {
    try {
      await startOperation;
    } catch (_) {
      _clear(startOperation);
      return;
    }

    final journeyId = _journeyId;
    if (journeyId == null || _finishSent) {
      _clear(startOperation);
      return;
    }
    _finishSent = true;
    debugRunEvent('network.session_finish', {
      'session_id': journeyId,
      'reason': reason,
    });
    try {
      final response = await _post(
        _uri('/api/v1/journeys/${Uri.encodeComponent(journeyId)}/finish'),
        body: {'reason': reason},
      );
      final payload = _payload(response, operation: 'finish the journey');
      if (_string(payload, 'id', context: 'journey') != journeyId ||
          _string(payload, 'status', context: 'journey') != 'finished') {
        throw const ListeningApiException(
          'The API did not finish the journey.',
        );
      }
      debugRunEvent('network.session_finished', {'session_id': journeyId});
    } finally {
      _clear(startOperation);
    }
  }

  Future<http.Response> _post(
    Uri endpoint, {
    required Map<String, Object?> body,
  }) {
    return _client
        .post(
          endpoint,
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'ngrok-skip-browser-warning': 'true',
          },
          body: jsonEncode(body),
        )
        .timeout(requestTimeout);
  }

  Map<String, dynamic> _payload(
    http.Response response, {
    required String operation,
  }) {
    if (response.statusCode != 200) {
      debugRunEvent('network.request_error', {
        'operation': operation,
        'status': response.statusCode,
      });
      final detail = response.body.trim();
      throw ListeningApiException(
        'Could not $operation: HTTP ${response.statusCode}'
        '${detail.isEmpty ? '.' : ' (${_short(detail)}).'}',
      );
    }
    try {
      final payload = jsonDecode(response.body);
      if (payload is Map<String, dynamic>) return payload;
    } on FormatException {
      // Reported as one transport error below.
    }
    throw ListeningApiException('Could not $operation: invalid JSON.');
  }

  String _string(
    Map<String, dynamic> payload,
    String key, {
    required String context,
  }) {
    final value = payload[key];
    if (value is! String || value.isEmpty) {
      throw ListeningApiException('The $context has no $key.');
    }
    return value;
  }

  int _int(
    Map<String, dynamic> payload,
    String key, {
    required String context,
  }) {
    final value = payload[key];
    if (value is! int) {
      throw ListeningApiException('The $context has no valid $key.');
    }
    return value;
  }

  int? _optionalInt(Object? value, {required String key}) {
    if (value == null) return null;
    if (value is int) return value;
    throw ListeningApiException('The story has no valid $key.');
  }

  num _number(Map<String, dynamic> payload, String key) {
    final value = payload[key];
    if (value is! num) {
      throw ListeningApiException('The story has no valid $key.');
    }
    return value;
  }

  DateTime _dateTime(Map<String, dynamic> payload, String key) {
    final value = payload[key];
    final parsed = value is String ? DateTime.tryParse(value) : null;
    if (parsed == null) {
      throw ListeningApiException('The story has no valid $key.');
    }
    return parsed;
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  String _short(String value) =>
      value.length <= 200 ? value : '${value.substring(0, 200)}…';

  void _clear(Future<void> startOperation) {
    if (!identical(_startOperation, startOperation)) return;
    _startOperation = null;
    _journeyId = null;
    _startedAt = null;
    _finishRequested = false;
    _finishSent = false;
    _seenStoryIds.clear();
  }
}

class ListeningApiException implements Exception {
  const ListeningApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

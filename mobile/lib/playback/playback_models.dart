import '../listening/listening_models.dart';

class SpeechMetadata {
  const SpeechMetadata({
    required this.engine,
    required this.voiceIdentifier,
    required this.voiceName,
    required this.voiceLocale,
    required this.rate,
    required this.platform,
    required this.platformVersion,
    required this.appVersion,
  });

  final String engine;
  final String voiceIdentifier;
  final String? voiceName;
  final String voiceLocale;
  final double rate;
  final String platform;
  final String platformVersion;
  final String appVersion;

  Map<String, Object?> toJson() => {
    'engine': engine,
    'voice_identifier': voiceIdentifier,
    'voice_name': voiceName,
    'voice_locale': voiceLocale,
    'rate': rate,
    'platform': platform,
    'platform_version': platformVersion,
    'app_version': appVersion,
  };

  factory SpeechMetadata.fromJson(Map<String, dynamic> json) {
    return SpeechMetadata(
      engine: json['engine'] as String,
      voiceIdentifier: json['voice_identifier'] as String,
      voiceName: json['voice_name'] as String?,
      voiceLocale: json['voice_locale'] as String,
      rate: (json['rate'] as num).toDouble(),
      platform: json['platform'] as String,
      platformVersion: json['platform_version'] as String,
      appVersion: json['app_version'] as String,
    );
  }
}

enum SpeechPlaybackEventType { started, progress, completed, cancelled, failed }

class SpeechPlaybackEvent {
  const SpeechPlaybackEvent({
    required this.type,
    required this.spokenCharacters,
    this.errorCode,
    this.errorMessage,
  });

  final SpeechPlaybackEventType type;
  final int spokenCharacters;
  final String? errorCode;
  final String? errorMessage;
}

class PlaybackAttempt {
  const PlaybackAttempt({
    required this.sessionId,
    required this.deliveryId,
    required this.preparedAt,
    required this.sessionElapsedMs,
    required this.position,
    required this.speech,
    this.startedAt,
  });

  final String sessionId;
  final String deliveryId;
  final DateTime preparedAt;
  final int sessionElapsedMs;
  final LocationObservation position;
  final SpeechMetadata speech;
  final DateTime? startedAt;

  bool get started => startedAt != null;

  PlaybackAttempt markStarted(DateTime at) => PlaybackAttempt(
    sessionId: sessionId,
    deliveryId: deliveryId,
    preparedAt: preparedAt,
    sessionElapsedMs: sessionElapsedMs,
    position: position,
    speech: speech,
    startedAt: at,
  );

  Map<String, Object?> toJson() => {
    'session_id': sessionId,
    'delivery_id': deliveryId,
    'prepared_at': preparedAt.toUtc().toIso8601String(),
    'session_elapsed_ms': sessionElapsedMs,
    'position': playbackPositionJson(position),
    'speech': speech.toJson(),
    'started_at': startedAt?.toUtc().toIso8601String(),
  };

  factory PlaybackAttempt.fromJson(Map<String, dynamic> json) {
    return PlaybackAttempt(
      sessionId: json['session_id'] as String,
      deliveryId: json['delivery_id'] as String,
      preparedAt: DateTime.parse(json['prepared_at'] as String),
      sessionElapsedMs: json['session_elapsed_ms'] as int,
      position: playbackPositionFromJson(
        json['position'] as Map<String, dynamic>,
      ),
      speech: SpeechMetadata.fromJson(json['speech'] as Map<String, dynamic>),
      startedAt: json['started_at'] == null
          ? null
          : DateTime.parse(json['started_at'] as String),
    );
  }
}

class PlaybackReport {
  const PlaybackReport({
    required this.sessionId,
    required this.deliveryId,
    required this.clientEventId,
    required this.sequence,
    required this.eventType,
    required this.occurredAt,
    required this.sessionElapsedMs,
    required this.playbackElapsedMs,
    required this.spokenCharacters,
    required this.position,
    required this.speech,
    this.errorCode,
    this.errorMessage,
  });

  final String sessionId;
  final String deliveryId;
  final String clientEventId;
  final int sequence;
  final String eventType;
  final DateTime occurredAt;
  final int sessionElapsedMs;
  final int playbackElapsedMs;
  final int spokenCharacters;
  final LocationObservation position;
  final SpeechMetadata speech;
  final String? errorCode;
  final String? errorMessage;

  bool get isTerminal => eventType != 'started';

  Map<String, Object?> toApiJson() => {
    'client_event_id': clientEventId,
    'sequence': sequence,
    'event_type': eventType,
    'occurred_at': occurredAt.toUtc().toIso8601String(),
    'session_elapsed_ms': sessionElapsedMs,
    'playback_elapsed_ms': playbackElapsedMs,
    'spoken_characters': spokenCharacters,
    'position': playbackPositionJson(position),
    'speech': speech.toJson(),
    if (errorCode != null || errorMessage != null)
      'error': {'code': errorCode, 'message': errorMessage},
  };

  Map<String, Object?> toJson() => {
    'session_id': sessionId,
    'delivery_id': deliveryId,
    ...toApiJson(),
  };

  factory PlaybackReport.fromJson(Map<String, dynamic> json) {
    final error = json['error'] as Map<String, dynamic>?;
    return PlaybackReport(
      sessionId: json['session_id'] as String,
      deliveryId: json['delivery_id'] as String,
      clientEventId: json['client_event_id'] as String,
      sequence: json['sequence'] as int,
      eventType: json['event_type'] as String,
      occurredAt: DateTime.parse(json['occurred_at'] as String),
      sessionElapsedMs: json['session_elapsed_ms'] as int,
      playbackElapsedMs: json['playback_elapsed_ms'] as int,
      spokenCharacters: json['spoken_characters'] as int,
      position: playbackPositionFromJson(
        json['position'] as Map<String, dynamic>,
      ),
      speech: SpeechMetadata.fromJson(json['speech'] as Map<String, dynamic>),
      errorCode: error?['code'] as String?,
      errorMessage: error?['message'] as String?,
    );
  }
}

Map<String, Object?> playbackPositionJson(LocationObservation position) => {
  'measured_at': position.measuredAt.toUtc().toIso8601String(),
  'latitude': position.latitude,
  'longitude': position.longitude,
  'accuracy_m': position.accuracyMeters,
};

LocationObservation playbackPositionFromJson(Map<String, dynamic> json) {
  return LocationObservation(
    measuredAt: DateTime.parse(json['measured_at'] as String),
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    accuracyMeters: (json['accuracy_m'] as num).toDouble(),
    speedMetersPerSecond: 0,
  );
}

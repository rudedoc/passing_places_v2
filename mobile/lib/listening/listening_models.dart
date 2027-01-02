import 'dart:math' as math;

enum ListeningPhase {
  ready,
  findingLocation,
  listening,
  speaking,
  offline,
  paused,
}

extension ListeningPhaseLabel on ListeningPhase {
  String get label => switch (this) {
    ListeningPhase.ready => 'Ready',
    ListeningPhase.findingLocation => 'Finding your location',
    ListeningPhase.listening => 'Listening',
    ListeningPhase.speaking => 'Speaking',
    ListeningPhase.offline => 'Offline',
    ListeningPhase.paused => 'Paused',
  };
}

class LocationObservation {
  const LocationObservation({
    required this.measuredAt,
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.speedMetersPerSecond,
    this.courseDegrees,
    this.altitudeMeters = 0,
    this.altitudeAccuracyMeters = 0,
    this.rawCourseDegrees = 0,
    this.courseAccuracyDegrees = 0,
    this.speedAccuracyMetersPerSecond = 0,
    this.floor,
    this.isMocked = false,
    this.hasAccuracy = true,
    this.hasAltitude = false,
    this.hasAltitudeAccuracy = false,
    this.hasCourse = false,
    this.hasCourseAccuracy = false,
    this.hasSpeed = true,
    this.hasSpeedAccuracy = false,
  });

  final DateTime measuredAt;
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final double speedMetersPerSecond;
  final double? courseDegrees;
  final double altitudeMeters;
  final double altitudeAccuracyMeters;
  final double rawCourseDegrees;
  final double courseAccuracyDegrees;
  final double speedAccuracyMetersPerSecond;
  final int? floor;
  final bool isMocked;
  final bool hasAccuracy;
  final bool hasAltitude;
  final bool hasAltitudeAccuracy;
  final bool hasCourse;
  final bool hasCourseAccuracy;
  final bool hasSpeed;
  final bool hasSpeedAccuracy;
}

class StoryRequest {
  const StoryRequest({
    required this.sessionId,
    required this.sequence,
    required this.routeSequence,
    required this.sessionStartedAt,
    required this.observation,
  });

  final String sessionId;
  final int sequence;
  final int routeSequence;
  final DateTime sessionStartedAt;
  final LocationObservation observation;
}

/// Where the server allows the map to place a story. The server derives it
/// from the story's location evidence; the client draws it and never sharpens
/// it. Only an exact claim has a zero radius and may be drawn as a pin.
class StoryLocation {
  const StoryLocation({
    required this.claim,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
  });

  static const exactClaim = 'exact';

  /// Returns null unless [payload] is a complete, plausible location. The map
  /// is optional to a delivery, so a malformed location never blocks speech.
  static StoryLocation? tryParse(Object? payload) {
    if (payload is! Map) return null;
    final claim = payload['claim'];
    final latitude = payload['latitude'];
    final longitude = payload['longitude'];
    final radius = payload['radius_m'];
    if (claim is! String ||
        latitude is! num ||
        longitude is! num ||
        radius is! num ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        !radius.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180 ||
        radius < 0 ||
        (radius == 0 && claim != exactClaim)) {
      return null;
    }
    return StoryLocation(
      claim: claim,
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      radiusMeters: radius.toDouble(),
    );
  }

  final String claim;
  final double latitude;
  final double longitude;
  final double radiusMeters;

  bool get isExact => radiusMeters == 0;
}

/// Where a story's place was from the traveller when the server issued it, so
/// the screen can reinforce the spoken lead-in ("Coming up on your right").
///
/// [relation] and [side] are what the server said. "On your right" predicts the
/// side the place will be passed on, and the server sometimes declines to, so a
/// null [side] means no side was said. The measurements are a snapshot of the
/// moment of issue, for diagnostics. For a direction that follows the traveller
/// use `StoryPointer`, which is worked out from the story's mark on every fix.
enum PlacingRelation { here, ahead, abeam, passed, nearby }

enum PlacingSide { left, right }

class StoryPlacing {
  const StoryPlacing({
    this.leadIn,
    this.relation,
    this.side,
    this.distanceMeters,
    this.relativeBearingDegrees,
    this.lateralMeters,
  });

  static const _relations = {
    'here': PlacingRelation.here,
    'ahead': PlacingRelation.ahead,
    'abeam': PlacingRelation.abeam,
    'passed': PlacingRelation.passed,
    'nearby': PlacingRelation.nearby,
  };
  static const _sides = {'left': PlacingSide.left, 'right': PlacingSide.right};

  /// Returns null unless [payload] is a complete, plausible placing. A cue is
  /// optional to a delivery, so a malformed or unfamiliar one is dropped whole
  /// rather than half-drawn, and never blocks speech.
  static StoryPlacing? tryParse(Object? payload) {
    if (payload is! Map) return null;
    final leadIn = payload['lead_in'];
    final relation = payload['relation'];
    final side = payload['side'];
    final measured = payload['measured'];
    if (leadIn is! String? || relation is! String? || side is! String?) {
      return null;
    }
    if (relation != null && !_relations.containsKey(relation)) return null;
    if (side != null && !_sides.containsKey(side)) return null;
    // A side is only ever spoken as part of a lead-in that places the story.
    if (side != null && (relation == null || leadIn == null)) return null;
    if (measured is! Map?) return null;

    final distance = measured?['distance_m'];
    final bearing = measured?['relative_bearing_deg'];
    final lateral = measured?['lateral_m'];
    if (distance is! num? || bearing is! num? || lateral is! num?) return null;
    if (distance != null && (!distance.isFinite || distance < 0)) return null;
    if (bearing != null && (!bearing.isFinite || bearing.abs() > 180)) {
      return null;
    }
    if (lateral != null && (!lateral.isFinite || lateral < 0)) return null;
    // The server names a side from a measured bearing, and on that side of it.
    if (side != null &&
        (bearing == null || (bearing > 0) != (side == 'right'))) {
      return null;
    }

    return StoryPlacing(
      leadIn: leadIn,
      relation: _relations[relation],
      side: _sides[side],
      distanceMeters: distance?.toDouble(),
      relativeBearingDegrees: bearing?.toDouble(),
      lateralMeters: lateral?.toDouble(),
    );
  }

  /// The words the server spoke before the narration, already part of the
  /// transcript. Null when the story's location is too vague to point at.
  final String? leadIn;
  final PlacingRelation? relation;
  final PlacingSide? side;

  /// As measured at issue, for diagnostics. Positive bearings are to the right
  /// of the heading; null when the heading could not be trusted.
  final double? distanceMeters;
  final double? relativeBearingDegrees;
  final double? lateralMeters;
}

/// What the server answered an observation with: a story to speak now, or the
/// reason the road is quiet. The reason was thrown away before; a traveller
/// deserves to know whether nothing is near or something is being timed.
class StoryDecision {
  const StoryDecision.play(StoryScript this.story) : reason = null;

  const StoryDecision.wait(this.reason) : story = null;

  final StoryScript? story;
  final String? reason;
}

/// The journey's clock, as the screen and the list of stories both say it.
String formatJourneyClock(Duration duration) {
  final minutes = duration.inMinutes.toString().padLeft(2, '0');
  final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// What to say while nothing is being spoken. The server names the reason;
/// these are the words for it, and an unfamiliar one falls back to the plain
/// sentence, never a key from the wire.
String quietWords(String? reason) => switch (reason) {
  'waiting_for_better_candidate' => 'timing a story for the place ahead',
  'minimum_start_gap' => 'a quiet moment after the last story',
  'stale_fix' => 'waiting for a fresh position',
  'poor_accuracy' => 'waiting for a steadier position',
  _ => 'nothing nearby has earned a word',
};

/// What the server knows of a story beyond what is spoken: shown, never said.
/// All of it may be missing (an older server, or a place with no Irish name),
/// and a story is told without it.
class StoryContext {
  const StoryContext({
    this.author,
    this.irishName,
    this.storyPage,
    this.placePage,
    this.moreHere = 0,
  });

  factory StoryContext.parse(Map<String, dynamic> json) => StoryContext(
    author: _words(json['author']),
    irishName: _words(json['place_ga']),
    storyPage: _page(json['story_url']),
    placePage: _page(json['place_url']),
    moreHere: switch (json['more_here']) {
      final int count when count > 0 => count,
      _ => 0,
    },
  );

  static String? _words(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static Uri? _page(Object? value) {
    final page = value is String ? Uri.tryParse(value) : null;
    return page != null &&
            page.hasAuthority &&
            (page.isScheme('https') || page.isScheme('http'))
        ? page
        : null;
  }

  final String? author;
  final String? irishName;
  final Uri? storyPage;
  final Uri? placePage;

  /// How many other stories the website has of the same place.
  final int moreHere;

  Map<String, Object?> toJson() => {
    'author': ?author,
    'place_ga': ?irishName,
    'story_url': ?storyPage?.toString(),
    'place_url': ?placePage?.toString(),
    if (moreHere > 0) 'more_here': moreHere,
  };
}

/// A story the journey has told, kept so the traveller can look back at it.
/// Only what a person reads again; the server keeps the record of record.
class Telling {
  const Telling({
    required this.title,
    required this.place,
    required this.source,
    required this.transcript,
    required this.at,
    this.year,
    this.about = const StoryContext(),
  });

  factory Telling.of(StoryScript story, Duration at) => Telling(
    title: story.title,
    place: story.place,
    source: story.source,
    transcript: story.transcript,
    year: story.year,
    about: story.about,
    at: at,
  );

  factory Telling.fromJson(Map<String, dynamic> json) => Telling(
    title: json['title'] as String,
    place: json['place'] as String,
    source: json['source'] as String,
    transcript: json['transcript'] as String,
    year: json['year'] as int?,
    about: StoryContext.parse(json),
    at: Duration(milliseconds: json['at_ms'] as int? ?? 0),
  );

  final String title;
  final String place;
  final String source;
  final String transcript;
  final int? year;
  final StoryContext about;

  /// How far into the journey it was told.
  final Duration at;

  Map<String, Object?> toJson() => {
    'title': title,
    'place': place,
    'source': source,
    'transcript': transcript,
    if (year != null) 'year': year,
    ...about.toJson(),
    'at_ms': at.inMilliseconds,
  };
}

/// A voice's reading of a story's words, to be played in place of saying them.
class StoryRecording {
  const StoryRecording({required this.url, required this.length});

  final Uri url;
  final Duration length;

  /// Returns null unless [payload] is whole and its file is on [server], the
  /// one the journey is with. Without it the phone says the words itself.
  static StoryRecording? tryParse(Object? payload, {required Uri server}) {
    if (payload is! Map) return null;
    final address = payload['url'];
    final seconds = payload['seconds'];
    if (address is! String || seconds is! num) return null;
    if (!seconds.isFinite || seconds <= 0 || seconds > 600) return null;
    final url = Uri.tryParse(address);
    if (url == null ||
        url.scheme != server.scheme ||
        url.authority != server.authority) {
      return null;
    }
    if (url.pathSegments.isEmpty || url.pathSegments.last.isEmpty) return null;
    return StoryRecording(
      url: url,
      length: Duration(milliseconds: (seconds * 1000).round()),
    );
  }
}

class StoryScript {
  const StoryScript({
    required this.deliveryId,
    required this.title,
    required this.place,
    required this.source,
    required this.transcript,
    this.recording,
    this.location,
    this.placing,
    this.year,
    this.about = const StoryContext(),
    this.snapshotId,
    this.textSha,
    this.policyVersion,
    this.issuedAt,
    this.expiresAt,
    this.maximumMovementMeters,
    this.distanceMeters,
    this.salience,
    this.issuedLatitude,
    this.issuedLongitude,
    this.sessionId,
  });

  final String deliveryId;
  final String title;
  final String place;
  final String source;
  final int? year;
  final StoryContext about;
  final String transcript;
  final StoryRecording? recording;
  final StoryLocation? location;
  final StoryPlacing? placing;
  final int? snapshotId;
  final String? textSha;
  final String? policyVersion;
  final DateTime? issuedAt;
  final DateTime? expiresAt;
  final double? maximumMovementMeters;
  final double? distanceMeters;
  final int? salience;
  final double? issuedLatitude;
  final double? issuedLongitude;
  final String? sessionId;

  bool canPlay({
    required DateTime at,
    LocationObservation? currentObservation,
  }) {
    final expiry = expiresAt;
    if (expiry != null && !at.isBefore(expiry)) return false;

    final maximumMovement = maximumMovementMeters;
    final latitude = issuedLatitude;
    final longitude = issuedLongitude;
    if (maximumMovement == null ||
        latitude == null ||
        longitude == null ||
        currentObservation == null) {
      return true;
    }

    return _distanceMeters(
          latitude,
          longitude,
          currentObservation.latitude,
          currentObservation.longitude,
        ) <=
        maximumMovement;
  }

  static double _distanceMeters(
    double fromLatitude,
    double fromLongitude,
    double toLatitude,
    double toLongitude,
  ) {
    const earthRadiusMeters = 6371008.8;
    final latitudeDelta = _radians(toLatitude - fromLatitude);
    final longitudeDelta = _radians(toLongitude - fromLongitude);
    final fromLatitudeRadians = _radians(fromLatitude);
    final toLatitudeRadians = _radians(toLatitude);
    final haversine =
        math.sin(latitudeDelta / 2) * math.sin(latitudeDelta / 2) +
        math.cos(fromLatitudeRadians) *
            math.cos(toLatitudeRadians) *
            math.sin(longitudeDelta / 2) *
            math.sin(longitudeDelta / 2);
    final boundedHaversine = haversine.clamp(0.0, 1.0);
    return earthRadiusMeters *
        2 *
        math.atan2(
          math.sqrt(boundedHaversine),
          math.sqrt(1 - boundedHaversine),
        );
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
}

class ListeningDiagnostics {
  const ListeningDiagnostics({
    required this.networkStatus,
    required this.selectedVoice,
    this.locationStatus = 'Waiting',
    this.locationError,
    this.lastObservation,
    this.deliveryId,
  });

  final String networkStatus;
  final String selectedVoice;
  final String locationStatus;
  final String? locationError;
  final LocationObservation? lastObservation;
  final String? deliveryId;

  ListeningDiagnostics copyWith({
    String? networkStatus,
    String? selectedVoice,
    String? locationStatus,
    String? locationError,
    bool clearLocationError = false,
    LocationObservation? lastObservation,
    String? deliveryId,
  }) {
    return ListeningDiagnostics(
      networkStatus: networkStatus ?? this.networkStatus,
      selectedVoice: selectedVoice ?? this.selectedVoice,
      locationStatus: locationStatus ?? this.locationStatus,
      locationError: clearLocationError
          ? null
          : locationError ?? this.locationError,
      lastObservation: lastObservation ?? this.lastObservation,
      deliveryId: deliveryId ?? this.deliveryId,
    );
  }
}

class ListeningState {
  const ListeningState({
    required this.phase,
    required this.isRunning,
    required this.elapsed,
    required this.storiesHeard,
    required this.diagnostics,
    this.currentStory,
    this.told = const [],
    this.quietReason,
    this.pauseReason,
    this.holdsLocation = false,
  });

  factory ListeningState.ready({required String selectedVoice}) {
    return ListeningState(
      phase: ListeningPhase.ready,
      isRunning: false,
      elapsed: Duration.zero,
      storiesHeard: 0,
      diagnostics: ListeningDiagnostics(
        networkStatus: 'Waiting',
        selectedVoice: selectedVoice,
      ),
    );
  }

  final ListeningPhase phase;

  /// Listening now. A paused journey is not running, but it has not ended.
  final bool isRunning;

  /// Why the journey is paused, in the words its record keeps; null unless it
  /// is.
  final String? pauseReason;

  /// Paused, with location still running: a pause the system imposed and is
  /// expected to lift. The traveller's position on the map stays live.
  final bool holdsLocation;

  bool get isPaused => phase == ListeningPhase.paused;

  /// A journey exists, running or paused, and only End finishes it.
  bool get hasJourney => isRunning || isPaused;

  /// Time spent listening: the clock stands still while the journey is paused.
  final Duration elapsed;
  final int storiesHeard;

  /// The story being spoken, or the last one spoken: it stays on the screen
  /// once it has finished, until another takes its place.
  final StoryScript? currentStory;

  /// Every story this journey has told, in the order they were told, so the
  /// traveller can look back at more than the last one.
  final List<Telling> told;

  /// Why nothing is being spoken, in the server's words; null while speaking.
  final String? quietReason;
  final ListeningDiagnostics diagnostics;

  ListeningState copyWith({
    ListeningPhase? phase,
    bool? isRunning,
    Duration? elapsed,
    int? storiesHeard,
    StoryScript? currentStory,
    List<Telling>? told,
    String? quietReason,
    bool clearQuietReason = false,
    ListeningDiagnostics? diagnostics,
    String? pauseReason,
    bool clearPauseReason = false,
    bool? holdsLocation,
  }) {
    return ListeningState(
      holdsLocation: holdsLocation ?? this.holdsLocation,
      pauseReason: clearPauseReason ? null : pauseReason ?? this.pauseReason,
      phase: phase ?? this.phase,
      isRunning: isRunning ?? this.isRunning,
      elapsed: elapsed ?? this.elapsed,
      storiesHeard: storiesHeard ?? this.storiesHeard,
      currentStory: currentStory ?? this.currentStory,
      told: told ?? this.told,
      quietReason: clearQuietReason ? null : quietReason ?? this.quietReason,
      diagnostics: diagnostics ?? this.diagnostics,
    );
  }
}

/// How far a journey's counters had got on the server.
class SessionCounters {
  const SessionCounters({
    this.lastObservationSequence = 0,
    this.lastTraceSequence = 0,
  });

  final int lastObservationSequence;
  final int lastTraceSequence;
}

/// A pause, a resume or the end of a journey, in the phone's own time.
class SessionEvent {
  const SessionEvent({
    required this.clientSessionId,
    required this.clientEventId,
    required this.sequence,
    required this.eventType,
    required this.reason,
    required this.occurredAt,
    required this.sessionElapsedMs,
  });

  static const paused = 'paused';
  static const resumed = 'resumed';
  static const ended = 'ended';

  final String clientSessionId;
  final String clientEventId;
  final int sequence;
  final String eventType;
  final String reason;
  final DateTime occurredAt;

  /// Time since the journey started, pauses included: the axis its playback
  /// events are placed on.
  final int sessionElapsedMs;

  Map<String, Object?> toApiJson() => {
    'client_event_id': clientEventId,
    'sequence': sequence,
    'event_type': eventType,
    'reason': reason,
    'occurred_at': occurredAt.toUtc().toIso8601String(),
    'session_elapsed_ms': sessionElapsedMs,
  };

  Map<String, Object?> toJson() => {
    'client_session_id': clientSessionId,
    ...toApiJson(),
  };

  factory SessionEvent.fromJson(Map<String, dynamic> json) => SessionEvent(
    clientSessionId: json['client_session_id'] as String,
    clientEventId: json['client_event_id'] as String,
    sequence: json['sequence'] as int,
    eventType: json['event_type'] as String,
    reason: json['reason'] as String,
    occurredAt: DateTime.parse(json['occurred_at'] as String),
    sessionElapsedMs: json['session_elapsed_ms'] as int,
  );
}

/// What the phone keeps about the journey under way, so that an app the system
/// removed can offer it again.
class SavedJourney {
  const SavedJourney({
    required this.clientSessionId,
    required this.startedAt,
    required this.storiesHeard,
    required this.eventSequence,
    required this.pausedFor,
    required this.lastAliveAt,
    this.told = const [],
    this.pausedAt,
    this.pauseReason,
  });

  final String clientSessionId;
  final DateTime startedAt;
  final int storiesHeard;

  /// What the journey has told so far: a journey picked up again keeps it.
  final List<Telling> told;

  /// The sequence of the last pause, resume or end recorded for the journey.
  final int eventSequence;

  /// Time spent in pauses that have closed.
  final Duration pausedFor;

  /// When the app last knew it was running: the closest the phone can say to
  /// when a journey was cut short.
  final DateTime lastAliveAt;
  final DateTime? pausedAt;
  final String? pauseReason;

  Map<String, Object?> toJson() => {
    'client_session_id': clientSessionId,
    'started_at': startedAt.toUtc().toIso8601String(),
    'stories_heard': storiesHeard,
    'told': told.map((telling) => telling.toJson()).toList(),
    'event_sequence': eventSequence,
    'paused_for_ms': pausedFor.inMilliseconds,
    'last_alive_at': lastAliveAt.toUtc().toIso8601String(),
    'paused_at': pausedAt?.toUtc().toIso8601String(),
    'pause_reason': pauseReason,
  };

  factory SavedJourney.fromJson(Map<String, dynamic> json) {
    final pausedAt = json['paused_at'];
    return SavedJourney(
      clientSessionId: json['client_session_id'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      storiesHeard: json['stories_heard'] as int,
      // A journey saved before the stories were kept simply has none.
      told: (json['told'] as List<Object?>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Telling.fromJson)
          .toList(),
      eventSequence: json['event_sequence'] as int,
      pausedFor: Duration(milliseconds: json['paused_for_ms'] as int),
      lastAliveAt: DateTime.parse(json['last_alive_at'] as String),
      pausedAt: pausedAt is String ? DateTime.parse(pausedAt) : null,
      pauseReason: json['pause_reason'] as String?,
    );
  }
}

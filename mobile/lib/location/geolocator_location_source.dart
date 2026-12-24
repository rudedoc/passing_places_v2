import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../debug/debug_run_log.dart';
import '../listening/listening_models.dart';
import '../listening/listening_ports.dart';

enum LocationTrackingPhase { idle, checking, tracking, stopped, error }

class GeolocatorLocationSource extends ChangeNotifier
    implements LocationSource {
  GeolocatorLocationSource({this.logLabel = 'listening'});

  final String logLabel;
  StreamSubscription<Position>? _subscription;
  Position? _previousPosition;
  int _generation = 0;

  LocationTrackingPhase phase = LocationTrackingPhase.idle;
  String permissionStatus = 'Not checked';
  String serviceStatus = 'Not checked';
  LocationObservation? lastObservation;
  Object? lastError;
  int updateCount = 0;

  bool get isTracking => _subscription != null;
  bool get canStart => !isTracking && phase != LocationTrackingPhase.checking;

  Future<void> inspect() async {
    if (isTracking) return;
    final generation = _generation;
    debugRunEvent('location.inspect', {'source': logLabel});
    phase = LocationTrackingPhase.checking;
    _notify();

    try {
      final results = await Future.wait<Object>([
        Geolocator.isLocationServiceEnabled(),
        Geolocator.checkPermission(),
      ]);
      if (generation != _generation) return;
      serviceStatus = (results[0] as bool) ? 'Enabled' : 'Disabled';
      permissionStatus = _permissionLabel(results[1] as LocationPermission);
      debugRunEvent('location.inspected', {
        'source': logLabel,
        'services': serviceStatus,
        'permission': permissionStatus,
      });
      phase = LocationTrackingPhase.idle;
      _notify();
    } catch (error) {
      if (generation != _generation) return;
      _recordError(error);
    }
  }

  @override
  Future<void> start({
    required void Function(LocationObservation observation) onObservation,
    required void Function(Object error) onError,
  }) async {
    if (isTracking) return;
    final generation = ++_generation;
    updateCount = 0;
    lastObservation = null;
    debugRunEvent('location.start', {
      'source': logLabel,
      'generation': generation,
    });

    phase = LocationTrackingPhase.checking;
    lastError = null;
    _notify();

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (generation != _generation) return;
    serviceStatus = serviceEnabled ? 'Enabled' : 'Disabled';
    debugRunEvent('location.services', {
      'source': logLabel,
      'status': serviceStatus,
    });
    if (!serviceEnabled) {
      final error = LocationSourceException('Location Services are disabled.');
      _recordError(error);
      throw error;
    }

    var permission = await Geolocator.checkPermission();
    if (generation != _generation) return;
    permissionStatus = _permissionLabel(permission);
    debugRunEvent('location.permission', {
      'source': logLabel,
      'status': permissionStatus,
    });
    _notify();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (generation != _generation) return;
      permissionStatus = _permissionLabel(permission);
      debugRunEvent('location.permission_result', {
        'source': logLabel,
        'status': permissionStatus,
      });
      _notify();
    }

    if (permission == LocationPermission.denied) {
      final error = LocationSourceException('Location permission was denied.');
      _recordError(error);
      throw error;
    }
    if (permission == LocationPermission.deniedForever) {
      final error = LocationSourceException(
        'Location permission is denied in Settings.',
      );
      _recordError(error);
      throw error;
    }

    _subscription =
        Geolocator.getPositionStream(
          locationSettings: _listeningSettings,
        ).listen(
          (position) {
            if (generation != _generation) {
              debugRunEvent('location.fix_ignored_after_stop', {
                'source': logLabel,
                'generation': generation,
              });
              return;
            }
            final observation = locationObservationFromPosition(
              position,
              previous: _previousPosition,
            );
            _previousPosition = position;
            lastObservation = observation;
            updateCount += 1;
            debugRunEvent('location.fix', {
              'source': logLabel,
              'sequence': updateCount,
              'measured_at': observation.measuredAt.toUtc().toIso8601String(),
              'fix_age_ms': DateTime.now()
                  .difference(observation.measuredAt)
                  .inMilliseconds,
              'latitude': observation.latitude,
              'longitude': observation.longitude,
              'accuracy_m': observation.accuracyMeters,
              'accuracy_reported': observation.hasAccuracy,
              'altitude_m': observation.altitudeMeters,
              'altitude_reported': observation.hasAltitude,
              'altitude_accuracy_m': observation.altitudeAccuracyMeters,
              'altitude_accuracy_reported': observation.hasAltitudeAccuracy,
              'speed_mps': observation.speedMetersPerSecond,
              'speed_reported': observation.hasSpeed,
              'speed_accuracy_mps': observation.speedAccuracyMetersPerSecond,
              'speed_accuracy_reported': observation.hasSpeedAccuracy,
              'raw_course_deg': observation.rawCourseDegrees,
              'course_reported': observation.hasCourse,
              'course_accuracy_deg': observation.courseAccuracyDegrees,
              'course_accuracy_reported': observation.hasCourseAccuracy,
              'decision_course_deg': observation.courseDegrees,
              'floor': observation.floor,
              'simulated': observation.isMocked,
            });
            phase = LocationTrackingPhase.tracking;
            lastError = null;
            _notify();
            onObservation(observation);
          },
          onError: (Object error) {
            if (generation != _generation) return;
            _recordError(error);
            onError(error);
          },
        );
    phase = LocationTrackingPhase.tracking;
    debugRunEvent('location.subscribed', {
      'source': logLabel,
      'distance_filter_m': 5,
      'background_updates':
          !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS,
    });
    _notify();
  }

  @override
  Future<void> stop() async {
    if (_subscription == null && phase == LocationTrackingPhase.stopped) return;

    _generation += 1;
    debugRunEvent('location.stop', {
      'source': logLabel,
      'updates_received': updateCount,
    });
    final subscription = _subscription;
    _subscription = null;
    _previousPosition = null;
    await subscription?.cancel();
    phase = LocationTrackingPhase.stopped;
    debugRunEvent('location.stopped', {
      'source': logLabel,
      'updates_received': updateCount,
    });
    _notify();
  }

  void _recordError(Object error) {
    debugRunEvent('location.error', {
      'source': logLabel,
      'error': error.toString(),
    });
    lastError = error;
    phase = LocationTrackingPhase.error;
    _notify();
  }

  void _notify() {
    if (hasListeners) notifyListeners();
  }
}

class LocationSourceException implements Exception {
  const LocationSourceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The longest gap between two simulated fixes across which a speed is worked
/// out: beyond it the traveller may have been placed somewhere new.
const _maximumSimulatedSpeedGap = Duration(seconds: 10);

/// A fix the operating system simulated in software (the iOS Simulator playing
/// a route) reports a course but never a speed, so the rule below, no course
/// without movement, discarded every simulated course and the Simulator could
/// not exercise anything that depends on a heading. Its speed is worked out
/// from the fix before it, as a receiver does. A real fix is never touched:
/// an unreported speed on a device stays unreported.
double? _simulatedSpeed(Position position, Position? previous) {
  if (!position.isMocked || previous == null || !previous.isMocked) return null;
  final elapsed = position.timestamp.difference(previous.timestamp);
  if (elapsed <= Duration.zero || elapsed > _maximumSimulatedSpeedGap) {
    return null;
  }
  final meters = Geolocator.distanceBetween(
    previous.latitude,
    previous.longitude,
    position.latitude,
    position.longitude,
  );
  return meters / (elapsed.inMilliseconds / 1000);
}

@visibleForTesting
LocationObservation locationObservationFromPosition(
  Position position, {
  Position? previous,
}) {
  final reportedSpeed = position.hasSpeed && position.speed >= 0;
  final simulatedSpeed = reportedSpeed
      ? null
      : _simulatedSpeed(position, previous);
  final speed = simulatedSpeed ?? position.speed;
  final hasAccuracy = position.hasAccuracy && position.accuracy >= 0;
  final hasAltitudeAccuracy =
      position.hasAltitudeAccuracy && position.altitudeAccuracy >= 0;
  final hasSpeed = reportedSpeed || simulatedSpeed != null;
  final hasSpeedAccuracy =
      position.hasSpeedAccuracy && position.speedAccuracy >= 0;
  final hasCourse = position.hasHeading && position.heading >= 0;
  final hasCourseAccuracy =
      position.hasHeadingAccuracy && position.headingAccuracy >= 0;
  final hasUsableCourse = hasCourse && hasSpeed && speed >= 0.5;

  return LocationObservation(
    measuredAt: position.timestamp,
    latitude: position.latitude,
    longitude: position.longitude,
    accuracyMeters: position.accuracy,
    altitudeMeters: position.altitude,
    altitudeAccuracyMeters: position.altitudeAccuracy,
    speedMetersPerSecond: speed,
    speedAccuracyMetersPerSecond: position.speedAccuracy,
    rawCourseDegrees: position.heading,
    courseDegrees: hasUsableCourse ? position.heading : null,
    courseAccuracyDegrees: position.headingAccuracy,
    floor: position.floor,
    isMocked: position.isMocked,
    hasAccuracy: hasAccuracy,
    hasAltitude: position.hasAltitude,
    hasAltitudeAccuracy: hasAltitudeAccuracy,
    hasCourse: hasCourse,
    hasCourseAccuracy: hasCourseAccuracy,
    hasSpeed: hasSpeed,
    hasSpeedAccuracy: hasSpeedAccuracy,
  );
}

LocationSettings get _listeningSettings {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    return AppleSettings(
      accuracy: LocationAccuracy.best,
      activityType: ActivityType.fitness,
      distanceFilter: 5,
      pauseLocationUpdatesAutomatically: false,
      showBackgroundLocationIndicator: true,
      allowBackgroundLocationUpdates: true,
    );
  }

  return const LocationSettings(
    accuracy: LocationAccuracy.best,
    distanceFilter: 5,
  );
}

String _permissionLabel(LocationPermission permission) => switch (permission) {
  LocationPermission.denied => 'Denied',
  LocationPermission.deniedForever => 'Denied in Settings',
  LocationPermission.whileInUse => 'While using the app',
  LocationPermission.always => 'Always',
  LocationPermission.unableToDetermine => 'Unable to determine',
};

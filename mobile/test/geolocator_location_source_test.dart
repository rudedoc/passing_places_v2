import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:passing_places/location/geolocator_location_source.dart';

void main() {
  test('preserves every reported position measurement', () {
    final measuredAt = DateTime.utc(2026, 9, 12, 12, 30);
    final observation = locationObservationFromPosition(
      Position(
        longitude: -6.3298,
        latitude: 53.3559,
        timestamp: measuredAt,
        accuracy: 4.2,
        altitude: 18.5,
        altitudeAccuracy: 2.1,
        heading: 82.4,
        headingAccuracy: 6.3,
        speed: 1.4,
        speedAccuracy: 0.3,
        floor: 2,
        isMocked: true,
        hasAccuracy: true,
        hasAltitude: true,
        hasAltitudeAccuracy: true,
        hasHeading: true,
        hasHeadingAccuracy: true,
        hasSpeed: true,
        hasSpeedAccuracy: true,
      ),
    );

    expect(observation.measuredAt, measuredAt);
    expect(observation.latitude, 53.3559);
    expect(observation.longitude, -6.3298);
    expect(observation.accuracyMeters, 4.2);
    expect(observation.altitudeMeters, 18.5);
    expect(observation.altitudeAccuracyMeters, 2.1);
    expect(observation.rawCourseDegrees, 82.4);
    expect(observation.courseDegrees, 82.4);
    expect(observation.courseAccuracyDegrees, 6.3);
    expect(observation.speedMetersPerSecond, 1.4);
    expect(observation.speedAccuracyMetersPerSecond, 0.3);
    expect(observation.floor, 2);
    expect(observation.isMocked, isTrue);
    expect(observation.hasAccuracy, isTrue);
    expect(observation.hasAltitude, isTrue);
    expect(observation.hasAltitudeAccuracy, isTrue);
    expect(observation.hasCourse, isTrue);
    expect(observation.hasCourseAccuracy, isTrue);
    expect(observation.hasSpeed, isTrue);
    expect(observation.hasSpeedAccuracy, isTrue);
  });

  test('does not send course while the device is stationary', () {
    final observation = locationObservationFromPosition(
      Position(
        longitude: -6.3298,
        latitude: 53.3559,
        timestamp: DateTime.utc(2026, 9, 12, 12, 30),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 82.4,
        headingAccuracy: 6.3,
        speed: 0,
        speedAccuracy: 0.3,
        hasAccuracy: true,
        hasHeading: true,
        hasHeadingAccuracy: true,
        hasSpeed: true,
        hasSpeedAccuracy: true,
      ),
    );

    expect(observation.rawCourseDegrees, 82.4);
    expect(observation.courseDegrees, isNull);
  });

  group('a fix the operating system simulated in software', () {
    Position simulated(
      double longitude, {
      required int second,
      bool mocked = true,
    }) => Position(
      longitude: longitude,
      latitude: 53.3559,
      timestamp: DateTime.utc(2026, 9, 12, 12, 30, second),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 90,
      headingAccuracy: -1,
      speed: -1,
      speedAccuracy: -1,
      isMocked: mocked,
      hasAccuracy: true,
      hasHeading: true,
    );

    test('has no speed or course on its own, as before', () {
      final observation = locationObservationFromPosition(
        simulated(-6.3298, second: 0),
      );

      expect(observation.hasSpeed, isFalse);
      expect(observation.courseDegrees, isNull);
    });

    test('takes its speed from the fix before it, which frees its course', () {
      final observation = locationObservationFromPosition(
        simulated(-6.3296, second: 1),
        previous: simulated(-6.3298, second: 0),
      );

      expect(observation.hasSpeed, isTrue);
      expect(observation.speedMetersPerSecond, closeTo(13.3, 0.5));
      expect(observation.courseDegrees, 90);
    });

    test('standing still has a speed of nothing, and so no course', () {
      final observation = locationObservationFromPosition(
        simulated(-6.3298, second: 1),
        previous: simulated(-6.3298, second: 0),
      );

      expect(observation.speedMetersPerSecond, 0);
      expect(observation.courseDegrees, isNull);
    });

    test('is not given a speed across a jump in time', () {
      final observation = locationObservationFromPosition(
        simulated(-6.3296, second: 40),
        previous: simulated(-6.3298, second: 0),
      );

      expect(observation.hasSpeed, isFalse);
      expect(observation.courseDegrees, isNull);
    });

    test('a real fix with no reported speed is never given one', () {
      final observation = locationObservationFromPosition(
        simulated(-6.3296, second: 1, mocked: false),
        previous: simulated(-6.3298, second: 0, mocked: false),
      );

      expect(observation.hasSpeed, isFalse);
      expect(observation.courseDegrees, isNull);
    });
  });

  test('rejects Core Location negative course sentinels', () {
    final observation = locationObservationFromPosition(
      Position(
        longitude: -6.3298,
        latitude: 53.3559,
        timestamp: DateTime.utc(2026, 9, 12, 12, 30),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: -1,
        headingAccuracy: -1,
        speed: 0,
        speedAccuracy: 0,
        hasAccuracy: true,
        hasHeading: true,
        hasHeadingAccuracy: true,
      ),
    );

    expect(observation.rawCourseDegrees, -1);
    expect(observation.courseAccuracyDegrees, -1);
    expect(observation.hasCourse, isFalse);
    expect(observation.hasCourseAccuracy, isFalse);
    expect(observation.courseDegrees, isNull);
  });
}

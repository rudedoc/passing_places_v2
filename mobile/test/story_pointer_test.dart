import 'package:flutter_test/flutter_test.dart';
import 'package:passing_places/listening/listening_models.dart';
import 'package:passing_places/location/story_pointer.dart';

void main() {
  final now = DateTime.utc(2026, 9, 18, 12, 33);

  LocationObservation fix({
    double latitude = 53.121,
    double longitude = -6.85,
    double? course = 90,
    double accuracy = 5,
    Duration age = const Duration(seconds: 1),
  }) => LocationObservation(
    measuredAt: now.subtract(age),
    latitude: latitude,
    longitude: longitude,
    accuracyMeters: accuracy,
    speedMetersPerSecond: 10,
    courseDegrees: course,
  );

  StoryLocation mark({
    double latitude = 53.121,
    double longitude = -6.845,
    double radius = 0,
    String claim = 'exact',
  }) => StoryLocation(
    claim: claim,
    latitude: latitude,
    longitude: longitude,
    radiusMeters: radius,
  );

  test('points at an exact place relative to the direction of travel', () {
    final ahead = StoryPointer.toward(mark(), fix(), now: now)!;
    expect(ahead.distanceMeters, closeTo(334, 3));
    expect(ahead.relativeBearingDegrees, closeTo(0, 1));
    expect(ahead.spreadDegrees, closeTo(0.9, 0.2), reason: '5 m of fix doubt');

    final toTheLeft = StoryPointer.toward(
      mark(latitude: 53.1237, longitude: -6.85),
      fix(),
      now: now,
    )!;
    expect(toTheLeft.relativeBearingDegrees, closeTo(-90, 1));

    final behind = StoryPointer.toward(
      mark(longitude: -6.855),
      fix(),
      now: now,
    )!;
    expect(behind.relativeBearingDegrees!.abs(), closeTo(180, 1));
  });

  test('swings as the traveller moves and turns: it predicts nothing', () {
    final place = mark(latitude: 53.1228, longitude: -6.845);
    final approaching = StoryPointer.toward(place, fix(), now: now)!;
    final alongside = StoryPointer.toward(
      place,
      fix(longitude: -6.845),
      now: now,
    )!;
    final afterTheBend = StoryPointer.toward(
      place,
      fix(longitude: -6.845, course: 0),
      now: now,
    )!;

    expect(approaching.relativeBearingDegrees, closeTo(-31, 2));
    expect(alongside.relativeBearingDegrees, closeTo(-90, 1));
    expect(
      afterTheBend.relativeBearingDegrees,
      closeTo(0, 1),
      reason: 'the road turned north, so the place is now dead ahead',
    );
  });

  test('is only as sharp as the place is: a circle is a wedge', () {
    final street = StoryPointer.toward(
      mark(radius: 150, claim: 'street'),
      fix(),
      now: now,
    )!;
    expect(street.hasDirection, isTrue);
    expect(
      street.spreadDegrees,
      closeTo(27.6, 1),
      reason: '155 m seen from 334 m',
    );

    final townland = StoryPointer.toward(
      mark(radius: 700, claim: 'townland'),
      fix(),
      now: now,
    )!;
    expect(townland.aroundHere, isTrue, reason: 'inside the circle');
    expect(townland.hasDirection, isFalse, reason: 'nothing may be pointed at');
    expect(townland.spreadDegrees, isNull);

    final onTopOfIt = StoryPointer.toward(
      mark(longitude: -6.85005),
      fix(accuracy: 8),
      now: now,
    )!;
    expect(onTopOfIt.aroundHere, isTrue, reason: '3 m away inside an 8 m fix');
  });

  test('has a distance but no direction without a trustworthy course', () {
    final stopped = StoryPointer.toward(mark(), fix(course: null), now: now)!;

    expect(stopped.distanceMeters, closeTo(334, 3));
    expect(stopped.aroundHere, isFalse);
    expect(stopped.hasDirection, isFalse);
  });

  test('is nothing without a mark, a fix, or a fresh fix', () {
    expect(StoryPointer.toward(null, fix(), now: now), isNull);
    expect(StoryPointer.toward(mark(), null, now: now), isNull);
    expect(
      StoryPointer.toward(
        mark(),
        fix(age: const Duration(seconds: 11)),
        now: now,
      ),
      isNull,
      reason: 'where the traveller was is not where they are',
    );
  });
}

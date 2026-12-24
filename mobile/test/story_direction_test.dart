import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passing_places/listening/listening_models.dart';
import 'package:passing_places/listening/story_direction.dart';
import 'package:passing_places/location/story_pointer.dart';

void main() {
  final now = DateTime.utc(2026, 9, 18, 12, 33);

  StoryPointer pointer({
    double markLatitude = 53.121,
    double markLongitude = -6.845,
    double radius = 0,
    double? course = 90,
  }) => StoryPointer.toward(
    StoryLocation(
      claim: radius == 0 ? 'exact' : 'townland',
      latitude: markLatitude,
      longitude: markLongitude,
      radiusMeters: radius,
    ),
    LocationObservation(
      measuredAt: now,
      latitude: 53.121,
      longitude: -6.85,
      accuracyMeters: 5,
      speedMetersPerSecond: 10,
      courseDegrees: course,
    ),
    now: now,
  )!;

  Future<void> show(WidgetTester tester, StoryPointer pointer) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: StoryDirection(pointer: pointer, live: true)),
          ),
        ),
      );

  Finder described(String label) => find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  );

  testWidgets('points at a place relative to the direction of travel', (
    tester,
  ) async {
    await show(tester, pointer());
    expect(find.text('330 m'), findsOneWidget);
    expect(
      described("The story's place is at 12 o'clock, 330 m away"),
      findsOneWidget,
    );

    // Due north of a traveller heading east: hard to the left.
    await show(tester, pointer(markLatitude: 53.1237, markLongitude: -6.85));
    expect(find.text('300 m'), findsOneWidget);
    expect(
      described("The story's place is at 9 o'clock, 300 m away"),
      findsOneWidget,
    );

    // Behind.
    await show(tester, pointer(markLongitude: -6.855));
    expect(
      described("The story's place is at 6 o'clock, 330 m away"),
      findsOneWidget,
    );
  });

  testWidgets('gives no direction from inside the doubt about the place', (
    tester,
  ) async {
    await show(tester, pointer(radius: 700));

    expect(find.text('around here'), findsOneWidget);
    expect(described("The story's place is around here"), findsOneWidget);
  });

  testWidgets('gives a distance alone without a trustworthy course', (
    tester,
  ) async {
    await show(tester, pointer(course: null));

    expect(find.text('330 m'), findsOneWidget);
    expect(
      described("The story's place is 330 m away; direction unknown"),
      findsOneWidget,
    );
  });

  testWidgets('says kilometres when the place is far', (tester) async {
    await show(tester, pointer(markLongitude: -6.82));

    expect(find.text('2.0 km'), findsOneWidget);
  });
}

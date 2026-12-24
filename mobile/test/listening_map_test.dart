import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:passing_places/app.dart';
import 'package:passing_places/listening/listening_controller.dart';
import 'package:passing_places/listening/listening_models.dart';
import 'package:passing_places/location/listening_map.dart';

import 'support/map_tiles.dart';
import 'widget_test.dart' as fixtures;

ListeningState stateAt(
  double latitude,
  double longitude, {
  StoryLocation? story,
  bool speaking = false,
}) => ListeningState(
  phase: speaking ? ListeningPhase.speaking : ListeningPhase.listening,
  isRunning: true,
  elapsed: Duration.zero,
  storiesHeard: 0,
  currentStory: story == null
      ? null
      : StoryScript(
          deliveryId: 'delivery-1',
          title: 'Wellington Monument',
          place: 'Phoenix Park',
          source: 'A source',
          transcript: 'A reviewed narration selected by the server.',
          location: story,
        ),
  diagnostics: ListeningDiagnostics(
    networkStatus: 'Online',
    selectedVoice: 'Test',
    lastObservation: LocationObservation(
      measuredAt: DateTime.now(),
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: 12,
      speedMetersPerSecond: 1,
    ),
  ),
);

void main() {
  testWidgets(
    'follows fixes, allows panning, and recenters on the latest fix',
    (tester) async {
      final tiles = TestTileProvider();
      Future<void> show(ListeningState state) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListeningMap(state: state, tileProvider: tiles),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // Everything written over the map, bar the attribution the tile
      // licence requires.
      List<String?> mapText() => tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data)
          .where((data) => data != '© OpenStreetMap contributors')
          .toList();
      BoxDecoration dot() =>
          tester
                  .widget<Container>(
                    find.byKey(const Key('current-location-marker')),
                  )
                  .decoration!
              as BoxDecoration;

      await show(ListeningState.ready(selectedVoice: 'Test'));
      expect(find.byKey(const Key('current-location-marker')), findsNothing);
      expect(mapText(), isEmpty, reason: 'nothing is written over the map');
      final map = tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!;

      await show(stateAt(53.3559, -6.3298));
      expect(map.camera.center.latitude, closeTo(53.3559, 0.00001));
      expect(map.camera.zoom, 16);
      expect(find.byKey(const Key('current-location-marker')), findsOneWidget);
      expect(mapText(), isEmpty, reason: 'nothing is written over the map');
      expect(dot().color, const Color(0xff1f6f4f), reason: 'live is filled');
      expect(
        tester
            .widget<CircleLayer>(find.byType(CircleLayer))
            .circles
            .single
            .radius,
        12,
      );

      await tester.drag(find.byType(FlutterMap), const Offset(100, 0));
      await tester.pumpAndSettle();
      final pannedCenter = map.camera.center;
      await show(stateAt(53.36, -6.32));
      expect(map.camera.center, pannedCenter);
      expect(
        tester
            .widget<MarkerLayer>(find.byType(MarkerLayer))
            .markers
            .single
            .point,
        const LatLng(53.36, -6.32),
      );

      await tester.tap(find.byKey(const Key('recenter-map')));
      await tester.pumpAndSettle();
      expect(map.camera.center.latitude, closeTo(53.36, 0.00001));
      expect(map.camera.center.longitude, closeTo(-6.32, 0.00001));

      await show(ListeningState.ready(selectedVoice: 'Test'));
      expect(mapText(), isEmpty, reason: 'not even when the position is old');
      expect(
        [dot().color, (dot().border! as Border).top.color],
        [const Color(0xffece7dd), const Color(0xff625d54)],
        reason: 'the dot says it instead: old or stopped is a hollow ring',
      );
      expect(find.bySemanticsLabel('Your last known location'), findsOneWidget);
      expect(map.camera.center.latitude, closeTo(53.36, 0.00001));
    },
  );

  testWidgets(
    'background fixes move the camera only after returning to the app',
    (tester) async {
      final tiles = TestTileProvider();
      Future<void> show(ListeningState state) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListeningMap(state: state, tileProvider: tiles),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(stateAt(53.3559, -6.3298));
      final map = tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await show(stateAt(53.36, -6.32));
      expect(map.camera.center.latitude, closeTo(53.3559, 0.00001));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(map.camera.center.latitude, closeTo(53.36, 0.00001));
    },
  );

  group('story location', () {
    late TestTileProvider tiles;
    setUp(() => tiles = TestTileProvider());

    Finder described(String label) => find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == label,
    );

    // A spoken, marked story pulses for as long as it is spoken, so there is
    // nothing to settle: two frames place the camera.
    Future<MapController> show(
      WidgetTester tester,
      ListeningState state, {
      bool reduceMotion = false,
    }) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData.fromView(tester.view)
              .copyWith(disableAnimations: reduceMotion),
          child: MaterialApp(
            home: Scaffold(
              body: ListeningMap(state: state, tileProvider: tiles),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      return tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!;
    }

    testWidgets('marks an exact story as a dot and frames it while spoken', (
      tester,
    ) async {
      const monument = StoryLocation(
        claim: 'exact',
        latitude: 53.3493,
        longitude: -6.3032,
        radiusMeters: 0,
      );

      final map = await show(tester, stateAt(53.3559, -6.3298));
      expect(find.byKey(const Key('story-point')), findsNothing);

      await show(
        tester,
        stateAt(53.3559, -6.3298, story: monument, speaking: true),
      );
      expect(
        tester
            .widget<MarkerLayer>(find.byKey(const Key('story-point')))
            .markers
            .single
            .point,
        const LatLng(53.3493, -6.3032),
      );
      expect(find.byKey(const Key('story-area')), findsNothing);
      expect(described('The story is at this spot'), findsOneWidget);
      expect(
        find.textContaining('The story is'),
        findsNothing,
        reason: 'the mark says it; no legend sits over the map',
      );
      expect(map.camera.zoom, lessThan(16));
      expect(map.camera.zoom, map.camera.zoom.roundToDouble());
      expect(
        map.camera.visibleBounds.contains(const LatLng(53.3559, -6.3298)),
        isTrue,
      );
      expect(
        map.camera.visibleBounds.contains(const LatLng(53.3493, -6.3032)),
        isTrue,
      );

      await show(tester, stateAt(53.3559, -6.3298, story: monument));
      expect(find.byKey(const Key('story-point')), findsOneWidget);
      expect(map.camera.zoom, 16);
      expect(map.camera.center.latitude, closeTo(53.3559, 0.00001));
    });

    testWidgets('marks a vaguer story as a circle with no centre dot', (
      tester,
    ) async {
      const townland = StoryLocation(
        claim: 'townland',
        latitude: 53.3600,
        longitude: -6.3400,
        radiusMeters: 700,
      );

      final map = await show(
        tester,
        stateAt(53.3559, -6.3298, story: townland, speaking: true),
      );

      final circle = tester
          .widget<CircleLayer>(find.byKey(const Key('story-area')))
          .circles
          .single;
      expect(
        [circle.point, circle.radius, circle.useRadiusInMeter],
        [const LatLng(53.36, -6.34), 700, true],
      );
      expect(find.byKey(const Key('story-point')), findsNothing);
      expect(
        described('The story is somewhere within this circle'),
        findsOneWidget,
        reason: 'the legend is gone from the map, not from a screen reader',
      );
      expect(find.textContaining('The story is'), findsNothing);
      for (final bearing in [0, 90, 180, 270]) {
        expect(
          map.camera.visibleBounds.contains(
            const Distance().offset(const LatLng(53.36, -6.34), 700, bearing),
          ),
          isTrue,
          reason: 'the whole circle stays in view (bearing $bearing)',
        );
      }
    });

    testWidgets('pulses the mark of the story being spoken, and only that', (
      tester,
    ) async {
      // About 70 m from the traveller, so the mark stays on screen when the
      // camera returns to street zoom once the story is heard.
      const monument = StoryLocation(
        claim: 'exact',
        latitude: 53.3563,
        longitude: -6.3290,
        radiusMeters: 0,
      );
      Size ring() => tester.getSize(find.byKey(const Key('story-point-ring')));

      await show(
        tester,
        stateAt(53.3559, -6.3298, story: monument, speaking: true),
      );
      expect(tester.hasRunningAnimations, isTrue);
      final early = ring();
      final dot = tester.getSize(find.byKey(const Key('story-point-dot')));
      await tester.pump(const Duration(milliseconds: 900));
      expect(ring().width, greaterThan(early.width), reason: 'the ring leaves');
      expect(
        tester.getSize(find.byKey(const Key('story-point-dot'))),
        dot,
        reason: 'the dot itself never changes',
      );

      // The map's tiles fade in on their own, so stillness is read off the
      // ring itself: at rest it sits hidden under the dot.
      Future<void> expectStill() async {
        expect(find.byKey(const Key('story-point')), findsOneWidget);
        expect(ring(), dot);
        await tester.pump(const Duration(milliseconds: 900));
        expect(ring(), dot);
      }

      // Heard: brown and still.
      await show(tester, stateAt(53.3559, -6.3298, story: monument));
      await expectStill();

      // A traveller who has asked for less motion gets the mark without it.
      await show(
        tester,
        stateAt(53.3559, -6.3298, story: monument, speaking: true),
        reduceMotion: true,
      );
      await expectStill();
    });

    testWidgets('an area breathes but never changes the size it claims', (
      tester,
    ) async {
      const townland = StoryLocation(
        claim: 'townland',
        latitude: 53.3600,
        longitude: -6.3400,
        radiusMeters: 700,
      );
      CircleMarker area() => tester
          .widget<CircleLayer>(find.byKey(const Key('story-area')))
          .circles
          .single;

      await show(
        tester,
        stateAt(53.3559, -6.3298, story: townland, speaking: true),
      );
      final atRest = area();
      await tester.pump(const Duration(milliseconds: 1200));
      final breathedIn = area();

      expect(tester.hasRunningAnimations, isTrue);
      expect(breathedIn.color.a, greaterThan(atRest.color.a));
      expect(
        [breathedIn.radius, breathedIn.point, breathedIn.useRadiusInMeter],
        [atRest.radius, atRest.point, true],
        reason: 'the radius is the claim',
      );
    });

    testWidgets('leaves a panned map where the traveller put it', (
      tester,
    ) async {
      const monument = StoryLocation(
        claim: 'exact',
        latitude: 53.3493,
        longitude: -6.3032,
        radiusMeters: 0,
      );

      final map = await show(tester, stateAt(53.3559, -6.3298));
      await tester.drag(find.byType(FlutterMap), const Offset(100, 0));
      await tester.pumpAndSettle();
      final panned = map.camera.center;

      await show(
        tester,
        stateAt(53.3559, -6.3298, story: monument, speaking: true),
      );
      expect(map.camera.center, panned);
      expect(map.camera.zoom, 16);

      await tester.tap(find.byKey(const Key('recenter-map')));
      // The story is being spoken, so its mark is pulsing: nothing settles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        map.camera.visibleBounds.contains(const LatLng(53.3493, -6.3032)),
        isTrue,
      );

      await show(tester, stateAt(53.3559, -6.3298, story: monument));
      expect(map.camera.zoom, 16);
    });
  });

  for (final size in [const Size(320, 568), const Size(844, 390)]) {
    testWidgets('map, story, and the control at the foot fit $size', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final location = fixtures.ControllableLocationSource();
      final stories = fixtures.ControllableStoryService();
      final controller = ListeningController(
        locationSource: location,
        storyService: stories,
        speechEngine: fixtures.ControllableSpeechEngine(),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        PassingPlacesApp(
          controller: controller,
          mapTileProvider: TestTileProvider(),
        ),
      );
      await tester.tap(find.byKey(const Key('journey-button')));
      location.emit(fixtures.testObservation);
      stories.result.complete(fixtures.testStory);
      await tester.pump();

      expect(tester.takeException(), isNull);
      final buttonSize = tester.getSize(
        find.byKey(const Key('journey-button')),
      );
      expect(buttonSize.height, 56);
      final button = tester.getRect(find.byKey(const Key('journey-button')));
      expect(
        button.top,
        greaterThanOrEqualTo(
          tester.getRect(find.byKey(const Key('story-scroll'))).bottom,
        ),
        reason: 'the control is at the foot of the screen, under the story',
      );
      expect(button.bottom, lessThanOrEqualTo(size.height));
      expect(find.text('The Phoenix Park').hitTestable(), findsOneWidget);
      expect(
        find.byKey(const Key('listening-map')).hitTestable(),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('journey-button')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byKey(const Key('journey-button'))),
        button,
        reason: 'a second tap where Pause was must land on Resume, not End',
      );
      expect(
        tester.getRect(find.byKey(const Key('end-journey-button'))).bottom,
        lessThan(button.top),
      );
      expect(
        find.byKey(const Key('listening-map')).hitTestable(),
        findsOneWidget,
      );

      await controller.end();
      await tester.pumpWidget(const SizedBox());
    });
  }
}

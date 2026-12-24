import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passing_places/app.dart';
import 'package:passing_places/brand/opening.dart';
import 'package:passing_places/listening/listening_controller.dart';

import 'support/map_tiles.dart';
import 'widget_test.dart';

void main() {
  Future<_Shown> showOpening(
    WidgetTester tester, {
    bool reduceMotion = false,
  }) async {
    final shown = _Shown();
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(tester.view)
            .copyWith(disableAnimations: reduceMotion),
        child: MaterialApp(home: Opening(onDone: () => shown.done += 1)),
      ),
    );
    return shown;
  }

  double opacityOf(WidgetTester tester, Key key) => tester
      .widget<Opacity>(
        find
            .ancestor(of: find.byKey(key), matching: find.byType(Opacity))
            .first,
      )
      .opacity;

  Offset centreOf(WidgetTester tester, Key key) =>
      tester.getCenter(find.byKey(key));

  // Images decode on a real clock, which a widget test does not have: the
  // opening waits for them only so long, and that wait is what is pumped here.
  const imageWait = Duration(milliseconds: 400);

  testWidgets('begins on the frame the launch screen was showing', (
    tester,
  ) async {
    await showOpening(tester);
    final screen = tester.getSize(find.byKey(const Key('opening')));

    expect(
      tester.getSize(find.byKey(const Key('opening-emblem'))),
      const Size(120, 120),
    );
    expect(
      centreOf(tester, const Key('opening-emblem')),
      Offset(screen.width / 2, screen.height / 2),
      reason: 'the emblem, the same size, dead centre',
    );
    expect(opacityOf(tester, const Key('opening-wordmark')), 0);
    expect(opacityOf(tester, const Key('opening-contours')), 0);

    await tester.pump(imageWait);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'the rose rises, the name and the land arrive, and it lifts away',
    (tester) async {
      final shown = await showOpening(tester);
      final start = centreOf(tester, const Key('opening-emblem'));
      await tester.pump(imageWait);

      await tester.pump(const Duration(milliseconds: 1300));
      expect(
        centreOf(tester, const Key('opening-emblem')).dy,
        closeTo(start.dy - 34, 0.5),
      );
      expect(find.text('Passing Places'), findsOneWidget);
      expect(opacityOf(tester, const Key('opening-wordmark')), 1);
      expect(
        opacityOf(tester, const Key('opening-contours')),
        closeTo(0.34, 0.01),
      );
      expect(
        centreOf(tester, const Key('opening-wordmark')).dy,
        greaterThan(centreOf(tester, const Key('opening-emblem')).dy + 60),
        reason: 'the name sits clear beneath the rose',
      );
      expect(opacityOf(tester, const Key('opening')), 1);

      await tester.pump(const Duration(milliseconds: 700));
      expect(opacityOf(tester, const Key('opening')), lessThan(0.6));

      await tester.pumpAndSettle();
      expect(shown.done, 1);
    },
  );

  testWidgets('nothing moves for a traveller who asked for less motion', (
    tester,
  ) async {
    final shown = await showOpening(tester, reduceMotion: true);
    final start = centreOf(tester, const Key('opening-emblem'));
    await tester.pump(imageWait);

    await tester.pump(const Duration(milliseconds: 800));
    expect(centreOf(tester, const Key('opening-emblem')), start);
    expect(opacityOf(tester, const Key('opening-wordmark')), 1);
    final land = tester.widget<Transform>(
      find
          .ancestor(
            of: find.byKey(const Key('opening-contours')),
            matching: find.byType(Transform),
          )
          .first,
    );
    expect(land.transform.getMaxScaleOnAxis(), 1);

    await tester.pump(Opening.reducedDuration);
    await tester.pumpAndSettle();
    expect(shown.done, 1, reason: 'and it is over sooner');
  });

  testWidgets('plays over the app, which is whole and usable when it lifts', (
    tester,
  ) async {
    final controller = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: ControllableStoryService(),
      speechEngine: ControllableSpeechEngine(),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
        showOpening: true,
      ),
    );

    expect(find.byKey(const Key('opening')), findsOneWidget);
    expect(
      find.byKey(const Key('journey-button')),
      findsOneWidget,
      reason: 'the app is already built underneath',
    );
    await tester.tap(
      find.byKey(const Key('journey-button')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(controller.state.isRunning, isFalse, reason: 'but out of reach');

    await tester.pump(imageWait);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opening')), findsNothing);

    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    expect(controller.state.isRunning, isTrue);
    await controller.end();
  });

  testWidgets('a touch takes a traveller in a hurry straight to the app', (
    tester,
  ) async {
    final shown = await showOpening(tester);
    await tester.pump(imageWait);
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('opening')));
    await tester.pump(); // the first frame starts the clock on what remains
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();

    expect(shown.done, 1, reason: 'well inside the full two seconds');
  });
}

class _Shown {
  int done = 0;
}

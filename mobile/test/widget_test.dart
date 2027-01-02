import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passing_places/app.dart';
import 'package:passing_places/brand/brand_mark.dart';
import 'package:passing_places/listening/listening_controller.dart';
import 'package:passing_places/listening/listening_models.dart';
import 'package:passing_places/listening/listening_ports.dart';
import 'package:passing_places/listening/story_context.dart';
import 'package:passing_places/playback/playback_models.dart';

import 'support/map_tiles.dart';

void main() {
  testWidgets('moves from Start through the visible listening states', (
    tester,
  ) async {
    final location = ControllableLocationSource();
    final stories = ControllableStoryService();
    final speech = ControllableSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );

    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('00:00 · 0 stories'), findsOneWidget);
    expect(
      tester.widget<Image>(find.byType(Image).first).image,
      const AssetImage(BrandMark.asset),
      reason: 'the compass rose the website carries, not a stock icon',
    );
    expect(find.byIcon(Icons.explore_outlined), findsNothing);
    expect(find.text('nothing nearby has earned a word'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('story-scroll')),
        matching: find.byKey(const Key('session-facts')),
      ),
      findsNothing,
      reason: 'the session facts sit beside the status, not under the story',
    );

    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    expect(find.text('Finding your location'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(
      find.byKey(const Key('end-journey-button')),
      findsNothing,
      reason: 'a journey is ended from paused, never by one tap while it runs',
    );
    expect(stories.startedSessionIds, hasLength(1));

    location.emit(testObservation);
    await tester.pump();
    expect(find.text('Listening'), findsOneWidget);

    stories.result.complete(testStory);
    await tester.pump();
    expect(find.text('Speaking'), findsOneWidget);
    expect(find.text('The Phoenix Park'), findsOneWidget);
    expect(find.textContaining('reviewed narration'), findsOneWidget);
    expect(speech.spoken, [testStory.transcript]);

    speech.finished.complete();
    await tester.pump();
    expect(find.text('Listening'), findsOneWidget);
    expect(find.textContaining('· 1 story'), findsOneWidget);
    expect(stories.playbackAttempts, hasLength(1));
    expect(stories.playbackReports.map((report) => report.eventType), [
      'started',
      'completed',
    ]);
    expect(stories.playbackReports.map((report) => report.sequence), [1, 2]);
    expect(
      stories.playbackReports.last.spokenCharacters,
      testStory.transcript.length,
    );

    await controller.end();
    expect(stories.finishReasons, ['user']);
    expect(stories.sessionEventTypes, ['ended:user']);
  });

  testWidgets('Pause ignores a story response that arrives later', (
    tester,
  ) async {
    final location = ControllableLocationSource();
    final stories = ControllableStoryService();
    final speech = ControllableSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    location.emit(testObservation);
    await tester.pump();
    expect(find.text('Listening'), findsOneWidget);

    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);

    stories.result.complete(testStory);
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('The Phoenix Park'), findsNothing);
    expect(speech.spoken, isEmpty);
    expect(location.stopCount, 1);
    expect(speech.stopCount, 1);
    expect(
      stories.finishReasons,
      isEmpty,
      reason: 'a paused journey has not ended',
    );
    expect(stories.sessionEventTypes, ['paused:user']);

    await tester.tap(find.byKey(const Key('end-journey-button')));
    await tester.pump();
    expect(find.text('Ready'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(stories.finishReasons, ['user']);
    expect(stories.sessionEventTypes, ['paused:user', 'ended:user']);
  });

  testWidgets('records route fixes while a decision and speech are active', (
    tester,
  ) async {
    final location = ControllableLocationSource();
    final stories = ControllableStoryService();
    final speech = ControllableSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    location.emit(testObservation);
    await tester.pump();
    expect(stories.lastRequest?.routeSequence, 1);

    location.emit(testObservation);
    await tester.pump();
    expect(stories.routeSequences, [2]);

    stories.result.complete(testStory);
    await tester.pump();
    expect(find.text('Speaking'), findsOneWidget);
    location.emit(testObservation);
    await tester.pump();
    expect(stories.routeSequences, [2, 3]);

    await controller.end();
    speech.finished.complete();
  });

  testWidgets(
    'an audio interruption pauses the journey and its end resumes it',
    (tester) async {
      final location = ControllableLocationSource();
      final stories = ControllableStoryService();
      final speech = ControllableSpeechEngine();
      final interruptions = ControllableAudioInterruptionSource();
      final controls = ControllableListeningControls();
      final controller = ListeningController(
        locationSource: location,
        storyService: stories,
        speechEngine: speech,
        audioInterruptionSource: interruptions,
        listeningControls: controls,
      );
      addTearDown(controller.dispose);
      addTearDown(interruptions.close);
      addTearDown(controls.close);

      await tester.pumpWidget(
        PassingPlacesApp(
          mapTileProvider: TestTileProvider(),
          controller: controller,
        ),
      );
      await tester.tap(find.byKey(const Key('journey-button')));
      location.emit(testObservation);
      await tester.pump();
      stories.result.complete(testStory);
      await tester.pump();
      expect(find.text('Speaking'), findsOneWidget);

      interruptions.emit(AudioInterruptionKind.unknown);
      await tester.pump();
      await tester.pump();

      expect(find.text('Paused'), findsOneWidget);
      expect(speech.stopCount, 1);
      expect(
        location.stopCount,
        0,
        reason: 'location keeps the app alive to hear the interruption end',
      );
      expect(controls.pausesReleasingAudio, [false]);
      expect(stories.finishReasons, isEmpty);
      expect(stories.playbackReports.map((report) => report.eventType), [
        'started',
        'interrupted',
      ]);

      // A fix during the pause keeps the route whole and asks for no story.
      location.emit(testObservation);
      await tester.pump();
      expect(stories.callCount, 1);
      expect(stories.routeSequences, [2]);

      speech.finished.complete();
      await tester.pump();
      expect(
        find.textContaining('· 1 story'),
        findsOneWidget,
        reason:
            'a story a call cut off still told the traveller something, '
            'and it is in the list to read back',
      );

      interruptions.emit(AudioInterruptionKind.endedResume);
      await tester.pump();
      await tester.pump();

      expect(find.text('Listening'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(
        stories.startedSessionIds.toSet(),
        hasLength(1),
        reason: 'the same journey, not a new one',
      );
      expect(stories.sessionEventTypes, [
        'paused:audio_interruption',
        'resumed:interruption_ended',
      ]);

      await endJourney(tester, controller);
    },
  );

  testWidgets('another app speaking over the journey does not pause it', (
    tester,
  ) async {
    final stories = ControllableStoryService();
    final interruptions = ControllableAudioInterruptionSource();
    final controller = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
      audioInterruptionSource: interruptions,
    );
    addTearDown(controller.dispose);
    addTearDown(interruptions.close);

    await controller.start();
    interruptions.emit(AudioInterruptionKind.duck);
    await tester.pump();

    expect(controller.state.isRunning, isTrue);
    expect(stories.sessionEvents, isEmpty);

    await endJourney(tester, controller);
  });

  testWidgets('an interruption that hands the audio elsewhere stays paused', (
    tester,
  ) async {
    final location = ControllableLocationSource();
    final interruptions = ControllableAudioInterruptionSource();
    final controller = ListeningController(
      locationSource: location,
      storyService: ControllableStoryService(),
      speechEngine: ControllableSpeechEngine(),
      audioInterruptionSource: interruptions,
    );
    addTearDown(controller.dispose);
    addTearDown(interruptions.close);

    await controller.start();
    interruptions.emit(AudioInterruptionKind.pause);
    await tester.pump();
    expect(controller.state.holdsLocation, isTrue);

    interruptions.emit(AudioInterruptionKind.endedStay);
    await tester.pump();

    expect(controller.state.isPaused, isTrue);
    expect(controller.state.holdsLocation, isFalse);
    expect(location.stopCount, 1);

    await endJourney(tester, controller);
  });

  testWidgets('a pause the traveller chose is not lifted by the system', (
    tester,
  ) async {
    final interruptions = ControllableAudioInterruptionSource();
    final controller = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: ControllableStoryService(),
      speechEngine: ControllableSpeechEngine(),
      audioInterruptionSource: interruptions,
    );
    addTearDown(controller.dispose);
    addTearDown(interruptions.close);

    await controller.start();
    await controller.pause();
    interruptions.emit(AudioInterruptionKind.endedResume);
    await tester.pump();

    expect(controller.state.isPaused, isTrue);

    await endJourney(tester, controller);
  });

  testWidgets('an audio output disconnection pauses and waits to be resumed', (
    tester,
  ) async {
    final location = ControllableLocationSource();
    final stories = ControllableStoryService();
    final interruptions = ControllableAudioInterruptionSource();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
      audioInterruptionSource: interruptions,
    );
    addTearDown(controller.dispose);
    addTearDown(interruptions.close);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();

    interruptions.emit(AudioInterruptionKind.outputDisconnected);
    await tester.pump();
    await tester.pump();

    expect(find.text('Paused'), findsOneWidget);
    expect(location.stopCount, 1);
    expect(stories.finishReasons, isEmpty);
    expect(stories.sessionEventTypes, ['paused:audio_output_disconnected']);

    interruptions.emit(AudioInterruptionKind.endedResume);
    await tester.pump();
    expect(
      find.text('Paused'),
      findsOneWidget,
      reason: 'never carry on through the speaker unasked',
    );

    await endJourney(tester, controller);
  });

  testWidgets('system media commands pause, resume and end the journey', (
    tester,
  ) async {
    final stories = ControllableStoryService();
    final controls = ControllableListeningControls();
    final controller = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
      listeningControls: controls,
    );
    addTearDown(controller.dispose);
    addTearDown(controls.close);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    expect(controls.startedSessionIds, hasLength(1));

    controls.emit(ListeningControlCommand.pause);
    await tester.pump();
    await tester.pump();

    expect(find.text('Paused'), findsOneWidget);
    expect(controls.pausesReleasingAudio, [true]);
    expect(controls.stopCount, 0);

    controls.emit(ListeningControlCommand.play);
    await tester.pump();
    await tester.pump();

    expect(find.text('Finding your location'), findsOneWidget);
    expect(stories.finishReasons, isEmpty);

    controls.emit(ListeningControlCommand.pause);
    await tester.pump();
    controls.emit(ListeningControlCommand.stop);
    await tester.pump();
    await tester.pump();

    expect(find.text('Ready'), findsOneWidget);
    expect(stories.finishReasons, ['system_stop']);
    expect(controls.stopCount, 1);
    expect(stories.sessionEventTypes, [
      'paused:system_pause',
      'resumed:system_play',
      'paused:system_pause',
      'ended:system_stop',
    ]);
  });

  testWidgets('Resume continues the same journey with its clock and counters', (
    tester,
  ) async {
    var now = DateTime(2026, 9, 20, 10);
    final location = ControllableLocationSource();
    final stories = SequenceStoryService([null, null]);
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
      clock: () => now,
      decisionInterval: Duration.zero,
    );
    addTearDown(controller.dispose);

    await controller.start();
    location.emit(observationAt(now));
    await tester.pump();
    expect(stories.requests.map((request) => request.sequence), [1]);
    final sessionId = stories.requests.single.sessionId;

    now = now.add(const Duration(minutes: 10));
    await controller.pause();
    expect(controller.state.elapsed, const Duration(minutes: 10));

    now = now.add(const Duration(minutes: 30));
    await controller.resume();
    expect(
      controller.state.elapsed,
      const Duration(minutes: 10),
      reason: 'the clock stood still while the journey was paused',
    );

    location.emit(observationAt(now));
    await tester.pump();
    expect(stories.requests.map((request) => request.sequence), [1, 2]);
    expect(stories.requests.last.sessionId, sessionId);

    await controller.end();
  });

  testWidgets('a journey paused too long ago resumes as a new one', (
    tester,
  ) async {
    var now = DateTime(2026, 9, 20, 10);
    final stories = ControllableStoryService();
    final controller = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
      clock: () => now,
    );
    addTearDown(controller.dispose);

    await controller.start();
    await controller.pause();
    now = now.add(
      ListeningController.resumableFor + const Duration(minutes: 1),
    );
    await controller.resume();

    expect(controller.state.isRunning, isTrue);
    expect(stories.finishReasons, ['abandoned']);
    expect(stories.startedSessionIds.toSet(), hasLength(2));

    await controller.end();
  });

  testWidgets('a journey the server closed while paused begins again', (
    tester,
  ) async {
    final stories = ControllableStoryService();
    final controller = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
    );
    addTearDown(controller.dispose);

    await controller.start();
    await controller.pause();
    stories.closedSessionIds.addAll(stories.startedSessionIds);
    await controller.resume();

    expect(controller.state.isRunning, isTrue);
    expect(stories.finishReasons, ['closed_by_server']);
    expect(stories.startedSessionIds.toSet(), hasLength(2));

    await controller.end();
  });

  testWidgets('a journey the app was closed on comes back paused', (
    tester,
  ) async {
    var now = DateTime(2026, 9, 20, 10);
    final store = MemoryJourneyStore();
    final firstStories = ControllableStoryService();
    final first = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: firstStories,
      speechEngine: ControllableSpeechEngine(),
      journeyStore: store,
      clock: () => now,
    );
    await first.start();
    now = now.add(const Duration(minutes: 5));
    // The system removes the app: nothing is ended, nothing is paused.
    first.dispose();
    expect(firstStories.finishReasons, isEmpty);
    expect(store.saved, isNotNull);

    now = now.add(const Duration(minutes: 20));
    final location = ControllableLocationSource();
    final stories = ControllableStoryService()
      ..counters = const SessionCounters(
        lastObservationSequence: 7,
        lastTraceSequence: 40,
      );
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
      journeyStore: store,
      clock: () => now,
      decisionInterval: Duration.zero,
    );
    addTearDown(controller.dispose);
    await controller.restore();

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    expect(find.byKey(const Key('end-journey-button')), findsOneWidget);
    // Cut short when the app was last known alive, not when it reopened.
    final cutShort = stories.sessionEvents.single;
    expect(cutShort.eventType, SessionEvent.paused);
    expect(cutShort.reason, 'app_terminated');
    expect(cutShort.occurredAt, DateTime(2026, 9, 20, 10));

    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    expect(stories.startedSessionIds, firstStories.startedSessionIds);

    location.emit(observationAt(now));
    await tester.pump();
    expect(
      stories.lastRequest?.sequence,
      8,
      reason: 'the server kept the counters the phone lost',
    );
    expect(stories.lastRequest?.routeSequence, 41);

    await controller.end();
    expect(store.saved, isNull);
  });

  testWidgets('a journey closed on too long ago is ended, not offered', (
    tester,
  ) async {
    var now = DateTime(2026, 9, 20, 10);
    final store = MemoryJourneyStore();
    final first = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: ControllableStoryService(),
      speechEngine: ControllableSpeechEngine(),
      journeyStore: store,
      clock: () => now,
    );
    await first.start();
    await first.pause();
    first.dispose();

    now = now.add(const Duration(hours: 9));
    final stories = ControllableStoryService();
    final controller = ListeningController(
      locationSource: ControllableLocationSource(),
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
      journeyStore: store,
      clock: () => now,
    );
    addTearDown(controller.dispose);
    await controller.restore();

    expect(controller.state.phase, ListeningPhase.ready);
    expect(stories.sessionEventTypes, ['ended:abandoned']);
    expect(store.saved, isNull);
  });

  testWidgets('shows Offline when the story service cannot respond', (
    tester,
  ) async {
    final controller = ListeningController(
      locationSource: ImmediateLocationSource(),
      storyService: FailingStoryService(),
      speechEngine: ControllableSpeechEngine(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    await tester.pump();

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    await controller.end();
  });

  testWidgets('recovers after a temporary network failure', (tester) async {
    var now = DateTime(2026, 9, 13, 12);
    final location = ControllableLocationSource();
    final stories = IntermittentStoryService();
    final speech = ControllableSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
      clock: () => now,
      decisionInterval: const Duration(seconds: 5),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();

    location.emit(observationAt(now));
    await tester.pump();
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    now = now.add(const Duration(seconds: 5));
    location.emit(observationAt(now));
    await tester.pump();

    expect(find.text('Speaking'), findsOneWidget);
    expect(speech.spoken, [testStory.transcript]);

    await controller.end();
  });

  testWidgets('retries a fresh fix buffered during a failed request', (
    tester,
  ) async {
    var now = DateTime(2026, 9, 13, 12);
    final location = ControllableLocationSource();
    final stories = DelayedFailureStoryService();
    final speech = ControllableSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
      clock: () => now,
      decisionInterval: const Duration(seconds: 5),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();

    location.emit(observationAt(now));
    await tester.pump();
    expect(stories.callCount, 1);

    now = now.add(const Duration(seconds: 10));
    location.emit(observationAt(now));
    await tester.pump();
    expect(stories.callCount, 1);

    stories.firstRequest.completeError(StateError('network unavailable'));
    await tester.pump();
    await tester.pump();

    expect(stories.callCount, 2);
    expect(find.text('Speaking'), findsOneWidget);
    expect(speech.spoken, [testStory.transcript]);

    await controller.end();
  });

  testWidgets('Pause and End ignore a location fix that arrives later', (
    tester,
  ) async {
    final location = ControllableLocationSource();
    final stories = ControllableStoryService();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    expect(find.text('Finding your location'), findsOneWidget);

    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    location.emit(testObservation);
    await tester.pump();

    expect(find.text('Paused'), findsOneWidget);
    expect(stories.callCount, 0);
    expect(stories.routeSequences, isEmpty);

    await controller.end();
    location.emit(testObservation);
    await tester.pump();

    expect(find.text('Ready'), findsOneWidget);
    expect(stories.callCount, 0);
  });

  testWidgets('waits for a fresh fix before requesting a story', (
    tester,
  ) async {
    final now = DateTime(2026, 9, 12, 18);
    final location = ControllableLocationSource();
    final stories = ControllableStoryService();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
      clock: () => now,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();

    location.emit(
      LocationObservation(
        measuredAt: now.subtract(const Duration(seconds: 13)),
        latitude: 53.3659,
        longitude: -6.3219,
        accuracyMeters: 20,
        speedMetersPerSecond: 0,
      ),
    );
    await tester.pump();

    expect(find.text('Finding your location'), findsOneWidget);
    expect(stories.callCount, 0);

    location.emit(
      LocationObservation(
        measuredAt: now.subtract(const Duration(milliseconds: 100)),
        latitude: 53.3659,
        longitude: -6.3219,
        accuracyMeters: 15,
        speedMetersPerSecond: 0,
      ),
    );
    await tester.pump();

    expect(find.text('Listening'), findsOneWidget);
    expect(stories.callCount, 1);

    await controller.end();
  });

  testWidgets('retries a wait decision after the request interval', (
    tester,
  ) async {
    var now = DateTime(2026, 9, 12, 19);
    final location = ControllableLocationSource();
    final stories = SequenceStoryService([null, testStory]);
    final speech = ControllableSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
      clock: () => now,
      decisionInterval: const Duration(seconds: 5),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();

    location.emit(observationAt(now));
    await tester.pump();
    expect(stories.callCount, 1);

    now = now.add(const Duration(seconds: 3));
    location.emit(observationAt(now));
    await tester.pump();
    expect(stories.callCount, 1);

    now = now.add(const Duration(seconds: 2));
    location.emit(observationAt(now));
    await tester.pump();
    expect(stories.callCount, 2);
    expect(speech.spoken, [testStory.transcript]);

    await controller.end();
  });

  testWidgets('does not speak a delivery after moving beyond its allowance', (
    tester,
  ) async {
    final now = DateTime(2026, 9, 12, 19);
    final location = ControllableLocationSource();
    final stories = ControllableStoryService();
    final speech = ControllableSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
      clock: () => now,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    location.emit(observationAt(now));
    await tester.pump();
    location.emit(
      LocationObservation(
        measuredAt: now,
        latitude: 53.3659,
        longitude: -6.3298,
        accuracyMeters: 8,
        speedMetersPerSecond: 1.3,
      ),
    );
    await tester.pump();

    stories.result.complete(
      StoryScript(
        deliveryId: 'delivery-moved-away',
        title: 'Too far away',
        place: 'Dublin',
        source: 'A source',
        transcript: 'This should not be spoken.',
        expiresAt: now.add(const Duration(minutes: 1)),
        maximumMovementMeters: 100,
        issuedLatitude: 53.3559,
        issuedLongitude: -6.3298,
      ),
    );
    await tester.pump();

    expect(find.text('Listening'), findsOneWidget);
    expect(speech.spoken, isEmpty);
    await controller.end();
  });

  testWidgets('opens an injected debug speech lab', (tester) async {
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
        speechLabBuilder: (_) =>
            const Scaffold(body: Center(child: Text('Speech lab test'))),
      ),
    );

    await tester.tap(find.byKey(const Key('open-speech-lab')));
    await tester.pumpAndSettle();

    expect(find.text('Speech lab test'), findsOneWidget);
  });

  testWidgets('opens an injected debug location lab', (tester) async {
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
        locationLabBuilder: (_) =>
            const Scaffold(body: Center(child: Text('Location lab test'))),
      ),
    );

    await tester.tap(find.byKey(const Key('open-location-lab')));
    await tester.pumpAndSettle();

    expect(find.text('Location lab test'), findsOneWidget);
  });

  testWidgets(
    'the story card points at a placed story, and only a placed one',
    (tester) async {
      Future<ListeningController> hear(StoryScript story) async {
        final location = ControllableLocationSource();
        final stories = ControllableStoryService();
        final controller = ListeningController(
          locationSource: location,
          storyService: stories,
          speechEngine: ControllableSpeechEngine(),
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          PassingPlacesApp(
            key: UniqueKey(),
            mapTileProvider: TestTileProvider(),
            controller: controller,
          ),
        );
        await tester.tap(find.byKey(const Key('journey-button')));
        location.emit(testObservation);
        await tester.pump();
        stories.result.complete(story);
        await tester.pump();
        await tester.pump();
        return controller;
      }

      final unplaced = await hear(testStory);
      expect(find.text('The Phoenix Park'), findsOneWidget);
      expect(
        find.byKey(const Key('story-direction-dial')),
        findsNothing,
        reason: 'the server placed nothing, so there is nothing to point at',
      );

      await unplaced.end();

      final placed = await hear(
        const StoryScript(
          deliveryId: 'delivery-placed',
          title: 'Saint Vincent\'s Centre',
          place: 'Dublin 7',
          source: 'A source',
          transcript: 'Coming up on your right. Built about 1890.',
          // About 330 m due east of the test fix, which is heading 82°.
          location: StoryLocation(
            claim: 'exact',
            latitude: 53.3559,
            longitude: -6.3248,
            radiusMeters: 0,
          ),
        ),
      );
      expect(find.byKey(const Key('story-direction-dial')), findsOneWidget);
      expect(find.text('330 m'), findsOneWidget);
      await placed.end();
    },
  );

  testWidgets('diagnostics show where the server placed the current story', (
    tester,
  ) async {
    final location = ControllableLocationSource();
    final stories = ControllableStoryService();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: ControllableSpeechEngine(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    location.emit(testObservation);
    await tester.pump();
    await tester.tap(find.byKey(const Key('open-diagnostics')));
    await tester.pumpAndSettle();
    expect(find.text('Placed'), findsOneWidget);
    expect(find.text('ahead · right'), findsNothing);

    stories.result.complete(
      const StoryScript(
        deliveryId: 'delivery-placed',
        title: 'Saint Vincent\'s Centre',
        place: 'Dublin 7',
        source: 'A source',
        transcript: 'Coming up on your right. Built about 1890.',
        // About 330 m due east of the test fix, which is heading 82°.
        location: StoryLocation(
          claim: 'exact',
          latitude: 53.3559,
          longitude: -6.3248,
          radiusMeters: 0,
        ),
        placing: StoryPlacing(
          leadIn: 'Coming up on your right.',
          relation: PlacingRelation.ahead,
          side: PlacingSide.right,
          distanceMeters: 351,
          relativeBearingDegrees: 29,
          lateralMeters: 170,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('ahead · right'), findsOneWidget);
    expect(find.text('351 m · 29° right · 170 m off line'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^8° right ±1° · 33\d m$')),
      findsOneWidget,
      reason: 'the live pointer, from the mark and the latest fix',
    );

    await controller.end();
  });

  testWidgets('shows live diagnostics on their own page', (tester) async {
    final location = ControllableLocationSource();
    final controller = ListeningController(
      locationSource: location,
      storyService: ControllableStoryService(),
      speechEngine: ControllableSpeechEngine(),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    expect(find.text('Diagnostics'), findsNothing);

    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('open-diagnostics')));
    await tester.pumpAndSettle();

    expect(find.text('Diagnostics'), findsOneWidget);
    expect(find.text('Accuracy'), findsOneWidget);
    expect(
      find.textContaining('Produced using Copernicus data and information'),
      findsOneWidget,
      reason: 'the opening shows the contours, so the app credits their data',
    );
    expect(find.text('8 m'), findsNothing);

    location.emit(testObservation);
    await tester.pump();

    expect(find.text('8 m'), findsOneWidget);
    expect(find.text('82°'), findsOneWidget);

    await controller.end();
    await tester.pump();

    expect(location.stopCount, 1);
    expect(find.text('Diagnostics'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Diagnostics'), findsNothing);
    expect(find.text('Start'), findsOneWidget);
  });

  testWidgets('keeps every story the journey told, behind the count', (
    tester,
  ) async {
    var now = DateTime(2026, 9, 12, 19);
    final location = ControllableLocationSource();
    final stories = SequenceStoryService([testStory, secondStory]);
    final speech = InstantSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
      clock: () => now,
      decisionInterval: const Duration(seconds: 5),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    expect(
      find.byKey(const Key('open-stories-told')),
      findsNothing,
      reason: 'a journey that has told nothing offers nothing to look back at',
    );

    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    location.emit(observationAt(now));
    await tester.pump();

    now = now.add(const Duration(seconds: 5));
    location.emit(observationAt(now));
    await tester.pump();

    expect(speech.spoken, [testStory.transcript, secondStory.transcript]);
    expect(find.textContaining('· 2 stories'), findsOneWidget);
    expect(find.text('Weston St. John Joyce · 1921'), findsOneWidget);
    expect(
      find.byType(StoryLinks),
      findsNothing,
      reason: 'nothing more to tap on the card while the journey runs',
    );

    await tester.tap(find.byKey(const Key('open-stories-told')));
    await tester.pumpAndSettle();

    expect(find.text('Stories heard'), findsOneWidget);
    expect(find.text(testStory.title), findsOneWidget);
    expect(find.text(secondStory.title), findsOneWidget);
    expect(find.textContaining(testStory.transcript), findsOneWidget);
    expect(find.text('The neighborhood of Dublin'), findsOneWidget);
    expect(find.text('Weston St. John Joyce · 1921'), findsOneWidget);
    expect(find.text('Páirc an Fhionnuisce'), findsOneWidget);
    expect(
      find.text('Read the full passage ›'),
      findsOneWidget,
      reason: 'off the listening screen, a told story can be followed up',
    );
    expect(
      tester.getTopLeft(find.text(secondStory.title)).dy,
      lessThan(tester.getTopLeft(find.text(testStory.title)).dy),
      reason: 'the newest story is at the top',
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    await controller.pause();
    await tester.pump();
    expect(find.text('Read the full passage ›'), findsOneWidget);
    await controller.end();
  });

  testWidgets('says why the road is quiet, in words a traveller reads', (
    tester,
  ) async {
    final location = ControllableLocationSource();
    final stories = ControllableStoryService()
      ..waitReason = 'waiting_for_better_candidate';
    final speech = ControllableSpeechEngine();
    final controller = ListeningController(
      locationSource: location,
      storyService: stories,
      speechEngine: speech,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      PassingPlacesApp(
        mapTileProvider: TestTileProvider(),
        controller: controller,
      ),
    );
    await tester.tap(find.byKey(const Key('journey-button')));
    await tester.pump();
    location.emit(testObservation);
    await tester.pump();

    stories.result.complete(null);
    await tester.pump();

    expect(find.text('timing a story for the place ahead'), findsOneWidget);
    expect(find.text('nothing nearby has earned a word'), findsNothing);

    await controller.end();
  });

  test('an unfamiliar reason for the quiet falls back to the plain words', () {
    expect(
      quietWords('minimum_start_gap'),
      'a quiet moment after the last story',
    );
    expect(
      quietWords('a_reason_we_have_not_met'),
      'nothing nearby has earned a word',
    );
    expect(quietWords(null), 'nothing nearby has earned a word');
  });
}

/// Ending a journey cancels its interruption subscription, and that future
/// never completes on the fake clock a widget test runs on. The journey has
/// ended by the time `end` first waits, so the test does not wait for it.
Future<void> endJourney(WidgetTester tester, ListeningController controller) {
  unawaited(controller.end());
  return tester.pump();
}

LocationObservation get testObservation => LocationObservation(
  measuredAt: DateTime.now(),
  latitude: 53.3559,
  longitude: -6.3298,
  accuracyMeters: 8,
  speedMetersPerSecond: 1.3,
  courseDegrees: 82,
);

LocationObservation observationAt(DateTime measuredAt) => LocationObservation(
  measuredAt: measuredAt,
  latitude: 53.3559,
  longitude: -6.3298,
  accuracyMeters: 8,
  speedMetersPerSecond: 1.3,
  courseDegrees: 82,
);

final secondStory = StoryScript(
  deliveryId: 'delivery-2',
  title: 'The Magazine Fort',
  place: 'Phoenix Park',
  source: 'The neighborhood of Dublin',
  year: 1921,
  about: StoryContext(
    author: 'Weston St. John Joyce',
    irishName: 'Páirc an Fhionnuisce',
    storyPage: Uri.parse('https://passingplaces.app/stories/2'),
  ),
  transcript: 'Behold a proof of Irish sense, here Irish wit is seen.',
);

const testStory = StoryScript(
  deliveryId: 'delivery-1',
  title: 'The Phoenix Park',
  place: 'Dublin',
  source: 'A source',
  year: 1901,
  transcript: 'A reviewed narration selected by the server.',
);

/// Speaks and finishes at once, so a test can hear several stories in a row.
class InstantSpeechEngine implements SpeechEngine {
  final spoken = <String>[];
  final recordings = <StoryRecording?>[];
  final _playbackEvents = StreamController<SpeechPlaybackEvent>.broadcast(
    sync: true,
  );
  int stopCount = 0;

  @override
  String get selectedVoice => 'Test voice';

  @override
  SpeechMetadata get metadata => const SpeechMetadata(
    engine: 'test.engine',
    voiceIdentifier: 'test.voice',
    voiceName: 'Test voice',
    voiceLocale: 'en-IE',
    rate: 0.48,
    platform: 'test',
    platformVersion: '1',
    appVersion: '1',
  );

  @override
  Stream<SpeechPlaybackEvent> get playbackEvents => _playbackEvents.stream;

  @override
  Future<void> prepare() async {}

  @override
  Future<void> speak(String text, {StoryRecording? recording}) async {
    spoken.add(text);
    recordings.add(recording);
    _playbackEvents.add(
      const SpeechPlaybackEvent(
        type: SpeechPlaybackEventType.started,
        spokenCharacters: 0,
      ),
    );
    _playbackEvents.add(
      SpeechPlaybackEvent(
        type: SpeechPlaybackEventType.completed,
        spokenCharacters: text.length,
      ),
    );
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
  }
}

class ControllableLocationSource implements LocationSource {
  void Function(LocationObservation observation)? _onObservation;
  void Function(Object error)? _onError;
  int stopCount = 0;

  @override
  Future<void> start({
    required void Function(LocationObservation observation) onObservation,
    required void Function(Object error) onError,
  }) async {
    _onObservation = onObservation;
    _onError = onError;
  }

  void emit(LocationObservation observation) =>
      _onObservation?.call(observation);

  void fail(Object error) => _onError?.call(error);

  @override
  Future<void> stop() async {
    stopCount += 1;
  }
}

class ImmediateLocationSource implements LocationSource {
  @override
  Future<void> start({
    required void Function(LocationObservation observation) onObservation,
    required void Function(Object error) onError,
  }) async {
    onObservation(testObservation);
  }

  @override
  Future<void> stop() async {}
}

/// A story to play, or the quiet with the reason the server would have given.
StoryDecision decisionOf(StoryScript? story, String waitReason) =>
    story == null ? StoryDecision.wait(waitReason) : StoryDecision.play(story);

class ControllableStoryService extends StoryService {
  final result = Completer<StoryScript?>();

  /// Why the road is quiet, when the answer is no story.
  String waitReason = 'no_ready_delivery';
  int callCount = 0;
  StoryRequest? lastRequest;
  final startedSessionIds = <String>[];
  final finishReasons = <String>[];
  final routeSequences = <int>[];
  final playbackAttempts = <PlaybackAttempt>[];
  final playbackReports = <PlaybackReport>[];

  final sessionEvents = <SessionEvent>[];
  final closedSessionIds = <String>{};
  SessionCounters counters = const SessionCounters();

  @override
  Future<SessionCounters> startSession({
    required String clientSessionId,
    required DateTime startedAt,
  }) async {
    startedSessionIds.add(clientSessionId);
    if (closedSessionIds.contains(clientSessionId)) throw const JourneyClosed();
    return counters;
  }

  @override
  Future<void> recordSessionEvent(SessionEvent event) async {
    sessionEvents.add(event);
  }

  List<String> get sessionEventTypes => [
    for (final event in sessionEvents) '${event.eventType}:${event.reason}',
  ];

  @override
  Future<StoryDecision> nextStory(StoryRequest request) {
    callCount += 1;
    lastRequest = request;
    return result.future.then((story) => decisionOf(story, waitReason));
  }

  @override
  Future<void> preparePlayback(PlaybackAttempt attempt) async {
    playbackAttempts.add(attempt);
  }

  @override
  Future<void> recordPlaybackEvent(PlaybackReport report) async {
    playbackReports.add(report);
  }

  @override
  Future<void> recordRouteObservation({
    required String sessionId,
    required int sequence,
    required LocationObservation observation,
  }) async {
    routeSequences.add(sequence);
  }

  @override
  Future<void> finishSession({required String reason}) async {
    finishReasons.add(reason);
  }
}

class FailingStoryService extends StoryService {
  @override
  Future<StoryDecision> nextStory(StoryRequest request) {
    return Future<StoryDecision>.error(StateError('network unavailable'));
  }
}

class SequenceStoryService extends StoryService {
  SequenceStoryService(this.results);

  final List<StoryScript?> results;
  final requests = <StoryRequest>[];
  int callCount = 0;

  @override
  Future<StoryDecision> nextStory(StoryRequest request) async {
    requests.add(request);
    final result = results[callCount];
    callCount += 1;
    return decisionOf(result, 'no_ready_delivery');
  }
}

class IntermittentStoryService extends StoryService {
  int callCount = 0;

  @override
  Future<StoryDecision> nextStory(StoryRequest request) async {
    callCount += 1;
    if (callCount == 1) throw StateError('network unavailable');
    return StoryDecision.play(testStory);
  }
}

class DelayedFailureStoryService extends StoryService {
  final firstRequest = Completer<StoryScript?>();
  int callCount = 0;

  @override
  Future<StoryDecision> nextStory(StoryRequest request) {
    callCount += 1;
    return callCount == 1
        ? firstRequest.future.then(
            (story) => decisionOf(story, 'no_ready_delivery'),
          )
        : Future.value(StoryDecision.play(testStory));
  }
}

class ControllableSpeechEngine implements SpeechEngine {
  final finished = Completer<void>();
  final spoken = <String>[];
  final _playbackEvents = StreamController<SpeechPlaybackEvent>.broadcast(
    sync: true,
  );
  int stopCount = 0;
  bool _terminal = false;

  @override
  String get selectedVoice => 'Test voice';

  @override
  SpeechMetadata get metadata => const SpeechMetadata(
    engine: 'test.engine',
    voiceIdentifier: 'test.voice',
    voiceName: 'Test voice',
    voiceLocale: 'en-IE',
    rate: 0.48,
    platform: 'test',
    platformVersion: '1',
    appVersion: '1',
  );

  @override
  Stream<SpeechPlaybackEvent> get playbackEvents => _playbackEvents.stream;

  @override
  Future<void> prepare() async {}

  @override
  Future<void> speak(String text, {StoryRecording? recording}) {
    spoken.add(text);
    _playbackEvents.add(
      const SpeechPlaybackEvent(
        type: SpeechPlaybackEventType.started,
        spokenCharacters: 0,
      ),
    );
    return finished.future.whenComplete(() {
      if (_terminal) return;
      _terminal = true;
      _playbackEvents.add(
        SpeechPlaybackEvent(
          type: SpeechPlaybackEventType.completed,
          spokenCharacters: text.length,
        ),
      );
    });
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
    if (_terminal || spoken.isEmpty) return;
    _terminal = true;
    _playbackEvents.add(
      const SpeechPlaybackEvent(
        type: SpeechPlaybackEventType.cancelled,
        spokenCharacters: 0,
      ),
    );
  }
}

class MemoryJourneyStore implements JourneyStore {
  SavedJourney? saved;

  @override
  Future<SavedJourney?> load() async => saved;

  @override
  Future<void> save(SavedJourney journey) async {
    saved = journey;
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
}

class ControllableAudioInterruptionSource implements AudioInterruptionSource {
  final _interruptions = StreamController<AudioInterruptionKind>.broadcast(
    sync: true,
  );

  @override
  Stream<AudioInterruptionKind> get interruptions => _interruptions.stream;

  void emit(AudioInterruptionKind kind) => _interruptions.add(kind);

  Future<void> close() => _interruptions.close();
}

class ControllableListeningControls implements ListeningControls {
  final _commands = StreamController<ListeningControlCommand>.broadcast(
    sync: true,
  );
  final startedSessionIds = <String>[];
  final storyIds = <String>[];
  int listeningCount = 0;
  int stopCount = 0;
  final pausesReleasingAudio = <bool>[];

  @override
  Stream<ListeningControlCommand> get commands => _commands.stream;

  @override
  Future<void> showPaused({required bool releaseAudio}) async {
    pausesReleasingAudio.add(releaseAudio);
  }

  void emit(ListeningControlCommand command) => _commands.add(command);

  @override
  Future<void> startSession({required String sessionId}) async {
    startedSessionIds.add(sessionId);
  }

  @override
  Future<void> showStory(StoryScript story) async {
    storyIds.add(story.deliveryId);
  }

  @override
  Future<void> showListening() async {
    listeningCount += 1;
  }

  @override
  Future<void> stopSession() async {
    stopCount += 1;
  }

  Future<void> close() => _commands.close();
}

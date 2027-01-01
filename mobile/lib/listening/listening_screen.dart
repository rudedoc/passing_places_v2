import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../brand/brand_mark.dart';
import '../location/listening_map.dart';
import '../location/story_pointer.dart';
import 'diagnostics_screen.dart';
import 'listening_controller.dart';
import 'listening_models.dart';
import 'stories_told_screen.dart';
import 'story_context.dart';
import 'story_direction.dart';

const _card = Color(0xff1d1b18);
const _inkSecondary = Color(0xffaaa294);
const _hairline = Color(0xff37332d);
const _sign = Color(0xff8ab9a8);
const _amber = Color(0xffe0a63a);
const _rust = Color(0xffdd9673);

class ListeningScreen extends StatelessWidget {
  const ListeningScreen({
    required this.controller,
    this.speechLabBuilder,
    this.locationLabBuilder,
    this.mapTileProvider,
    super.key,
  });

  final ListeningController controller;
  final WidgetBuilder? speechLabBuilder;
  final WidgetBuilder? locationLabBuilder;
  final TileProvider? mapTileProvider;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        return Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Brand(
                    controller: controller,
                    speechLabBuilder: speechLabBuilder,
                    locationLabBuilder: locationLabBuilder,
                  ),
                  const SizedBox(height: 8),
                  // The clock and story count follow the status and drop
                  // beneath it when a long status label needs the width.
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      _Status(phase: state.phase),
                      _SessionFacts(state: state, controller: controller),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final map = ListeningMap(
                          state: state,
                          tileProvider: mapTileProvider,
                        );
                        final story = SingleChildScrollView(
                          key: const Key('story-scroll'),
                          child: _Story(state: state),
                        );
                        final control = _JourneyControl(
                          controller: controller,
                          state: state,
                        );
                        // The control sits at the foot of the screen, under
                        // the thumb. On a wide screen it takes the foot of
                        // the story's column, so the map keeps its height.
                        if (constraints.maxWidth >= 600) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 5, child: map),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 4,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(child: story),
                                    const SizedBox(height: 12),
                                    control,
                                  ],
                                ),
                              ),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 5, child: map),
                            const SizedBox(height: 12),
                            Expanded(flex: 4, child: story),
                            const SizedBox(height: 12),
                            control,
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One button carries the journey: Start, then Pause, then Resume. Ending it
/// is offered only once it is paused, so a stray tap on the road cannot lose
/// what the journey has already told. End journey opens above the main button,
/// which keeps its place: a second tap where Pause was lands on Resume.
class _JourneyControl extends StatelessWidget {
  const _JourneyControl({required this.controller, required this.state});

  final ListeningController controller;
  final ListeningState state;

  @override
  Widget build(BuildContext context) {
    final (label, icon) = state.isRunning
        ? ('Pause', Icons.pause_rounded)
        : state.isPaused
        ? ('Resume', Icons.play_arrow_rounded)
        : ('Start', Icons.play_arrow_rounded);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.isPaused) ...[
          OutlinedButton(
            key: const Key('end-journey-button'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              minimumSize: const Size.fromHeight(48),
              side: const BorderSide(color: _hairline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: () => unawaited(controller.end()),
            child: const Text('End journey'),
          ),
          const SizedBox(height: 8),
        ],
        FilledButton.icon(
          key: const Key('journey-button'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: () => unawaited(controller.toggle()),
          icon: Icon(icon, size: 24),
          label: Text(label),
        ),
      ],
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({
    required this.controller,
    this.speechLabBuilder,
    this.locationLabBuilder,
  });

  final ListeningController controller;
  final WidgetBuilder? speechLabBuilder;
  final WidgetBuilder? locationLabBuilder;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const BrandMark(),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Passing Places',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontSize: 22),
          ),
        ),
        if (speechLabBuilder != null)
          IconButton(
            key: const Key('open-speech-lab'),
            tooltip: 'Open speech lab',
            onPressed: () {
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: speechLabBuilder!));
            },
            icon: const Icon(Icons.record_voice_over_outlined),
          ),
        if (locationLabBuilder != null)
          IconButton(
            key: const Key('open-location-lab'),
            tooltip: 'Open location lab',
            onPressed: () {
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: locationLabBuilder!));
            },
            icon: const Icon(Icons.my_location_outlined),
          ),
        IconButton(
          key: const Key('open-diagnostics'),
          tooltip: 'Open diagnostics',
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DiagnosticsScreen(controller: controller),
              ),
            );
          },
          icon: const Icon(Icons.troubleshoot_outlined),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.phase});

  final ListeningPhase phase;

  @override
  Widget build(BuildContext context) {
    final color = switch (phase) {
      ListeningPhase.speaking => _amber,
      ListeningPhase.offline => _rust,
      ListeningPhase.ready || ListeningPhase.paused => _inkSecondary,
      _ => _sign,
    };

    return Semantics(
      liveRegion: true,
      label: 'Listening status: ${phase.label}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              phase.label,
              key: const Key('listening-status'),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _Story extends StatelessWidget {
  const _Story({required this.state});

  final ListeningState state;

  @override
  Widget build(BuildContext context) {
    final story = state.currentStory;
    if (story == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: _cardDecoration,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              quietWords(state.quietReason),
              key: const Key('quiet-words'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: _inkSecondary, fontFamily: 'Georgia'),
            ),
          ],
        ),
      );
    }

    // Which way the place is from the direction of travel, from the latest
    // fix: null when the server placed nothing or the fix is old.
    final pointer = StoryPointer.toward(
      story.location,
      state.diagnostics.lastObservation,
      now: DateTime.now(),
    );

    return Container(
      key: const Key('current-story'),
      clipBehavior: Clip.antiAlias,
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state.phase == ListeningPhase.speaking)
            Container(height: 3, color: _amber)
          else if (state.isRunning)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: Row(
                children: [
                  Container(width: 18, height: 1, color: _hairline),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      quietWords(state.quietReason),
                      key: const Key('quiet-words'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _inkSecondary,
                        fontFamily: 'Georgia',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StoryPlaceLine(
                            place: story.place,
                            about: story.about,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            story.title,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ],
                      ),
                    ),
                    if (pointer != null) ...[
                      const SizedBox(width: 12),
                      StoryDirection(
                        pointer: pointer,
                        live: state.phase == ListeningPhase.speaking,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '“${story.transcript}”',
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(fontFamily: 'Georgia'),
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 8),
                StoryCredit(
                  source: story.source,
                  about: story.about,
                  year: story.year,
                ),
                // Nothing more to tap while driving: the links wait for a pause.
                if (!state.isRunning) StoryLinks(about: story.about),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The journey's clock and what it has told. The count opens the stories
/// themselves: speech is gone once spoken, and a half-caught name is worth
/// reading again.
class _SessionFacts extends StatelessWidget {
  const _SessionFacts({required this.state, required this.controller});

  final ListeningState state;
  final ListeningController controller;

  @override
  Widget build(BuildContext context) {
    // What the journey has told, which is what the list behind this holds. A
    // story cut off by a call still told the traveller something; the counter
    // of stories spoken to the end stays on the journey's own record.
    final count = state.told.length;
    final stories = count == 1 ? '1 story' : '$count stories';
    final facts = Text(
      '${formatJourneyClock(state.elapsed)} · $stories',
      key: const Key('session-facts'),
      maxLines: 1,
      softWrap: false,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontSize: 14,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    if (state.told.isEmpty) return facts;

    return Semantics(
      button: true,
      label: 'Stories heard, $stories. Open the list.',
      child: InkWell(
        key: const Key('open-stories-told'),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => StoriesToldScreen(controller: controller),
            ),
          );
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The narrowest screens give the clock less room than it wants.
            Flexible(child: facts),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: _inkSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

const _cardDecoration = BoxDecoration(
  color: _card,
  border: Border.fromBorderSide(BorderSide(color: _hairline)),
  borderRadius: BorderRadius.all(Radius.circular(10)),
);

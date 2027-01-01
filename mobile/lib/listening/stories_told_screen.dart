import 'package:flutter/material.dart';

import 'listening_controller.dart';
import 'listening_models.dart';
import 'story_context.dart';

const _card = Color(0xff1d1b18);
const _inkSecondary = Color(0xffaaa294);
const _inkTertiary = Color(0xff7d766b);
const _hairline = Color(0xff37332d);

/// What this journey has told, newest first. Speech is gone as soon as it is
/// spoken; a traveller who half caught a name can read it here without leaving
/// the road behind. Opening or leaving it never touches the journey.
class StoriesToldScreen extends StatelessWidget {
  const StoriesToldScreen({required this.controller, super.key});

  final ListeningController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stories heard')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final told = controller.state.told.reversed.toList();
          if (told.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Nothing has been told yet on this journey.',
                  key: const Key('stories-told-empty'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: _inkSecondary, fontFamily: 'Georgia'),
                ),
              ),
            );
          }

          return ListView.separated(
            key: const Key('stories-told'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            itemCount: told.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _Telling(telling: told[index]),
          );
        },
      ),
    );
  }
}

class _Telling extends StatelessWidget {
  const _Telling({required this.telling});

  final Telling telling;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        color: _card,
        border: Border.fromBorderSide(BorderSide(color: _hairline)),
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: StoryPlaceLine(
                  place: telling.place,
                  about: telling.about,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formatJourneyClock(telling.at),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _inkTertiary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(telling.title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(
            '“${telling.transcript}”',
            style: theme.textTheme.bodyLarge?.copyWith(fontFamily: 'Georgia'),
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 6),
          StoryCredit(
            source: telling.source,
            about: telling.about,
            year: telling.year,
          ),
          StoryLinks(about: telling.about),
        ],
      ),
    );
  }
}

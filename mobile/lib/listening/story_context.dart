import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'listening_models.dart';

const _sign = Color(0xff8ab9a8);

/// Where a story is, with the place's Irish name beneath, as the road signs
/// give both.
class StoryPlaceLine extends StatelessWidget {
  const StoryPlaceLine({required this.place, required this.about, super.key});

  final String place;
  final StoryContext about;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(place, style: style),
        if (about.irishName case final irish?)
          Text(
            irish,
            locale: const Locale('ga'),
            style: style?.copyWith(fontStyle: FontStyle.italic),
          ),
      ],
    );
  }
}

/// The book a story is from: its title, then who wrote it and when.
class StoryCredit extends StatelessWidget {
  const StoryCredit({
    required this.source,
    required this.about,
    this.year,
    super.key,
  });

  final String source;
  final StoryContext about;
  final int? year;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    final written = [?about.author, ?year].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(source, style: style?.copyWith(fontStyle: FontStyle.italic)),
        if (written.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(written, style: style),
        ],
      ],
    );
  }
}

/// The website's pages of a story and of its place, for reading when stopped.
/// Not for the listening screen of a journey under way (AGENTS.md).
class StoryLinks extends StatelessWidget {
  const StoryLinks({required this.about, this.open = openPage, super.key});

  final StoryContext about;
  final Future<bool> Function(Uri page) open;

  /// Over the app rather than in the browser, so the journey keeps the screen.
  static Future<bool> openPage(Uri page) =>
      launchUrl(page, mode: LaunchMode.inAppBrowserView);

  @override
  Widget build(BuildContext context) {
    final more = about.moreHere;
    return Wrap(
      spacing: 20,
      children: [
        if (about.storyPage case final page?)
          _link(context, 'Read the full passage', page),
        if (about.placePage case final page? when more > 0)
          _link(
            context,
            '$more more ${more == 1 ? 'story' : 'stories'} here',
            page,
          ),
      ],
    );
  }

  Widget _link(BuildContext context, String words, Uri page) => TextButton(
    onPressed: () => _open(context, page),
    style: TextButton.styleFrom(
      foregroundColor: _sign,
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, 48),
    ),
    child: Text('$words ›', semanticsLabel: words),
  );

  Future<void> _open(BuildContext context, Uri page) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final opened = await open(page).catchError((_) => false);
    if (!opened) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('The page could not be opened.')),
      );
    }
  }
}

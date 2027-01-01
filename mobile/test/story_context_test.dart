import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passing_places/listening/listening_models.dart';
import 'package:passing_places/listening/story_context.dart';

void main() {
  const sent = {
    'author': 'Demetrius C. Boulger',
    'place_ga': 'An Seandroichead',
    'story_url': 'https://passingplaces.app/stories/3603',
    'place_url': 'https://passingplaces.app/places/38491',
    'more_here': 17,
  };

  test('reads what the server sends, and the same again once saved', () {
    final about = StoryContext.parse(sent);
    expect(about.toJson(), sent);
    expect(StoryContext.parse(about.toJson()).moreHere, 17);
  });

  test('anything missing or malformed is left out, never an error', () {
    final about = StoryContext.parse(const {
      'author': ' ',
      'place_ga': 7,
      'story_url': 'javascript:alert(1)',
      'place_url': '/places/7',
      'more_here': -1,
    });
    expect(about.toJson(), isEmpty);
  });

  Future<void> show(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

  testWidgets('credits the book, its author and its year', (tester) async {
    await show(
      tester,
      StoryCredit(
        source: 'The battle of the Boyne',
        about: StoryContext.parse(sent),
        year: 1911,
      ),
    );
    expect(find.text('The battle of the Boyne'), findsOneWidget);
    expect(find.text('Demetrius C. Boulger · 1911'), findsOneWidget);
  });

  testWidgets('opens the pages of the story and of its place', (tester) async {
    final opened = <String>[];
    Future<bool> open(Uri page) async {
      opened.add(page.path);
      return page.path.startsWith('/stories');
    }

    await show(tester, StoryLinks(about: StoryContext.parse(sent), open: open));
    await tester.tap(find.text('Read the full passage ›'));
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.text('17 more stories here ›'));
    await tester.pump();
    expect(opened, ['/stories/3603', '/places/38491']);
    expect(find.text('The page could not be opened.'), findsOneWidget);
  });

  testWidgets('one more story is a story, and none is not offered', (
    tester,
  ) async {
    await show(
      tester,
      StoryLinks(about: StoryContext.parse({...sent, 'more_here': 1})),
    );
    expect(find.text('1 more story here ›'), findsOneWidget);
    await show(
      tester,
      StoryLinks(about: StoryContext.parse({...sent, 'more_here': 0})),
    );
    expect(find.textContaining('more'), findsNothing);
  });
}

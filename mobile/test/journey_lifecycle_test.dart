import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:passing_places/journey/file_journey_store.dart';
import 'package:passing_places/listening/listening_models.dart';

void main() {
  final startedAt = DateTime.utc(2026, 9, 20, 10);
  const sessionId = '0b6f5a52-9a1e-4c55-8f0e-7d2b1c3a4e5f';

  test('the journey survives the app closing', () async {
    final directory = await Directory.systemTemp.createTemp('journey-test');
    addTearDown(() => directory.delete(recursive: true));
    final journeyFile = File('${directory.path}/journey.json');

    await FileJourneyStore(journeyFile).save(
      SavedJourney(
        clientSessionId: sessionId,
        startedAt: startedAt,
        storiesHeard: 3,
        told: const [
          Telling(
            title: 'The Wellington Monument',
            place: 'Phoenix Park',
            source: 'A month in Mayo',
            transcript: 'A traveller once passed it and called it ugly.',
            year: 1876,
            about: StoryContext(author: 'Sir C. Coote', moreHere: 3),
            at: Duration(minutes: 4, seconds: 20),
          ),
        ],
        eventSequence: 1,
        pausedFor: const Duration(minutes: 2),
        lastAliveAt: startedAt.add(const Duration(minutes: 9)),
        pausedAt: startedAt.add(const Duration(minutes: 9)),
        pauseReason: 'user',
      ),
    );

    final journey = await FileJourneyStore(journeyFile).load();

    expect(journey?.clientSessionId, sessionId);
    expect(journey?.storiesHeard, 3);
    // A journey picked up again keeps what it told, to look back at.
    expect(journey?.told.single.title, 'The Wellington Monument');
    expect(journey?.told.single.source, 'A month in Mayo');
    expect(journey?.told.single.year, 1876);
    expect(journey?.told.single.about.author, 'Sir C. Coote');
    expect(journey?.told.single.about.moreHere, 3);
    expect(journey?.told.single.at, const Duration(minutes: 4, seconds: 20));
    expect(journey?.pausedFor, const Duration(minutes: 2));
    expect(journey?.pausedAt, startedAt.add(const Duration(minutes: 9)));

    await FileJourneyStore(journeyFile).clear();
    expect(await FileJourneyStore(journeyFile).load(), isNull);
  });
}

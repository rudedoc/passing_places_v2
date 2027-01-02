import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:passing_places/listening/listening_models.dart';
import 'package:passing_places/listening/listening_ports.dart';
import 'package:passing_places/network/http_listening_service.dart';

void main() {
  final now = DateTime.utc(2026, 12, 24, 10);
  final startedAt = now.subtract(const Duration(minutes: 5));
  const journeyId = '0b6f5a52-9a1e-4c55-8f0e-7d2b1c3a4e5f';
  const base = 'http://localhost:3000';

  StoryRequest request(int sequence) => StoryRequest(
    sessionId: journeyId,
    sequence: sequence,
    routeSequence: sequence,
    sessionStartedAt: startedAt,
    observation: LocationObservation(
      measuredAt: now,
      latitude: 53.545,
      longitude: -6.77,
      accuracyMeters: 8,
      speedMetersPerSecond: 20,
      courseDegrees: 300,
    ),
  );

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);

  http.Response journey({String status = 'active', int sequence = 0}) => json({
    'id': journeyId,
    'status': status,
    'last_sequence': sequence,
    'stories_told': 0,
  });

  Map<String, Object?> story({String id = '$journeyId:238'}) => {
    'id': id,
    'story_id': 238,
    'title': 'Silver brooch found in castle yard',
    'place': 'Trim Castle, Trim, Meath',
    'source': 'Some Notices of the Castle and of the Ecclesiastical Buildings of Trim',
    'year': 1861,
    'text': 'Ahead, at Trim Castle in Trim. A brooch was dug up.',
    'location': {
      'claim': 'exact',
      'latitude': 53.5543,
      'longitude': -6.7887,
      'radius_m': 0,
    },
    'placing': {
      'lead_in': 'Ahead,',
      'relation': 'ahead',
      'side': null,
      'measured': {
        'distance_m': 1630,
        'relative_bearing_deg': 12.5,
        'lateral_m': null,
      },
    },
    'recording': {'url': '$base/recordings/5f1e.mp3', 'seconds': 26.4},
    'text_sha': 'abc123',
    'version': 'encounter-v1',
    'issued_at': now.toIso8601String(),
    'expires_at': now.add(const Duration(minutes: 1)).toIso8601String(),
    'maximum_movement_m': 2000,
    'distance_m': 1630,
  };

  HttpListeningService serviceFor(
    Future<http.Response> Function(http.Request) handler,
  ) => HttpListeningService(
    baseUrl: Uri.parse('$base/'),
    client: MockClient(handler),
    clock: () => now,
  );

  test('starts a journey by its id, sends a fix and speaks the story the server tells', () async {
    final requests = <http.Request>[];
    final service = serviceFor((request) async {
      requests.add(request);
      return request.url.path.endsWith('/observations')
          ? json({
              'journey_id': journeyId,
              'sequence': 1,
              'action': 'play',
              'story': story(),
            })
          : journey(sequence: 0);
    });

    await service.startSession(
      clientSessionId: journeyId,
      startedAt: startedAt,
    );
    final decision = await service.nextStory(request(1));

    expect(requests.map((request) => request.url.toString()), [
      '$base/api/v1/journeys',
      '$base/api/v1/journeys/$journeyId/observations',
    ]);
    expect(jsonDecode(requests.first.body), {
      'id': journeyId,
      'started_at': startedAt.toIso8601String(),
    });
    final sent = jsonDecode(requests.last.body) as Map<String, dynamic>;
    expect(sent['sequence'], 1);
    expect(sent['observation'], {
      'measured_at': now.toIso8601String(),
      'latitude': 53.545,
      'longitude': -6.77,
      'accuracy_m': 8.0,
      'speed_mps': 20.0,
      'course_deg': 300.0,
    });
    expect(
      requests.every(
        (request) => !request.headers.containsKey('Authorization'),
      ),
      isTrue,
      reason: 'nobody signs in',
    );

    final told = decision.story!;
    expect(told.deliveryId, '$journeyId:238');
    expect(told.snapshotId, 238);
    expect(told.title, 'Silver brooch found in castle yard');
    expect(told.place, 'Trim Castle, Trim, Meath');
    expect(told.year, 1861);
    expect(
      told.transcript,
      'Ahead, at Trim Castle in Trim. A brooch was dug up.',
    );
    expect(told.recording!.url, Uri.parse('$base/recordings/5f1e.mp3'));
    expect(told.recording!.length, const Duration(milliseconds: 26400));
    expect(told.location!.isExact, isTrue);
    expect(told.placing!.relation, PlacingRelation.ahead);
    expect(told.placing!.leadIn, 'Ahead,');
    expect(told.policyVersion, 'encounter-v1');
    expect(told.maximumMovementMeters, 2000);
    expect(told.about.toJson(), isEmpty, reason: 'an older server sends none');
  });

  test('a recording that is not whole, or not on the server, is left out', () {
    final server = Uri.parse(base);
    for (final payload in <Object?>[
      null,
      'x',
      {'url': '$base/recordings/a.mp3'},
      {'url': '$base/recordings/a.mp3', 'seconds': 0},
      {'url': '$base/recordings/a.mp3', 'seconds': 9000},
      {'url': '$base/', 'seconds': 20},
      {'url': '/recordings/a.mp3', 'seconds': 20},
      {'url': 'https://elsewhere.example/a.mp3', 'seconds': 20},
      {'url': 'file:///etc/hosts', 'seconds': 20},
    ]) {
      expect(
        StoryRecording.tryParse(payload, server: server),
        isNull,
        reason: '$payload',
      );
    }
  });

  test('a quiet answer carries its reason, and a story already told is not told again', () async {
    var answers = 0;
    final service = serviceFor((request) async {
      if (!request.url.path.endsWith('/observations')) return journey();
      answers += 1;
      return answers == 1
          ? json({
              'journey_id': journeyId,
              'sequence': 1,
              'action': 'wait',
              'reason': 'minimum_start_gap',
            })
          : json({
              'journey_id': journeyId,
              'sequence': answers,
              'action': 'play',
              'story': story(),
            });
    });
    await service.startSession(
      clientSessionId: journeyId,
      startedAt: startedAt,
    );

    expect((await service.nextStory(request(1))).reason, 'minimum_start_gap');
    expect((await service.nextStory(request(2))).story, isNotNull);
    expect(
      (await service.nextStory(request(3))).reason,
      'delivery_already_handled',
    );
  });

  test('picking a journey up again returns how far it got, and a finished one cannot be', () async {
    final resumed = serviceFor((request) async => journey(sequence: 7));
    final counters = await resumed.startSession(
      clientSessionId: journeyId,
      startedAt: startedAt,
    );
    expect(counters.lastObservationSequence, 7);

    final finished = serviceFor((request) async => journey(status: 'finished'));
    await expectLater(
      finished.startSession(clientSessionId: journeyId, startedAt: startedAt),
      throwsA(isA<JourneyClosed>()),
    );

    final closed = serviceFor(
      (request) async => request.url.path.endsWith('/observations')
          ? json({'error': 'journey_finished'}, 409)
          : journey(),
    );
    await closed.startSession(clientSessionId: journeyId, startedAt: startedAt);
    await expectLater(
      closed.nextStory(request(1)),
      throwsA(isA<JourneyClosed>()),
    );
  });

  test(
    'a start that never reached the server is asked again on resume',
    () async {
      var attempts = 0;
      final service = serviceFor((request) async {
        attempts += 1;
        if (attempts == 1) throw const SocketException('offline');
        return journey();
      });

      await expectLater(
        service.startSession(clientSessionId: journeyId, startedAt: startedAt),
        throwsA(anything),
      );
      await service.startSession(
        clientSessionId: journeyId,
        startedAt: startedAt,
      );
      expect(attempts, 2);
    },
  );

  test('a story that expired on the way is not spoken', () async {
    final late = Map<String, Object?>.of(story())
      ..['expires_at'] = now.toIso8601String();
    final service = serviceFor(
      (request) async => request.url.path.endsWith('/observations')
          ? json({
              'journey_id': journeyId,
              'sequence': 1,
              'action': 'play',
              'story': late,
            })
          : journey(),
    );
    await service.startSession(
      clientSessionId: journeyId,
      startedAt: startedAt,
    );
    await expectLater(
      service.nextStory(request(1)),
      throwsA(isA<ListeningApiException>()),
    );
  });

  test(
    'End finishes the journey with its reason, once, even while it is starting',
    () async {
      final finishes = <Map<String, dynamic>>[];
      final service = serviceFor((request) async {
        if (request.url.path.endsWith('/finish')) {
          finishes.add(jsonDecode(request.body) as Map<String, dynamic>);
          return journey(status: 'finished');
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return journey();
      });

      final starting = service.startSession(
        clientSessionId: journeyId,
        startedAt: startedAt,
      );
      await Future.wait([
        service.finishSession(reason: 'user'),
        service.finishSession(reason: 'user'),
        starting,
      ]);

      expect(finishes, [
        {'reason': 'user'},
      ]);
    },
  );
}

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'audio/system_audio_interruption_source.dart';
import 'audio/system_listening_controls.dart';
import 'config/runtime_config.dart';
import 'debug/debug_run_log.dart';
import 'journey/file_journey_store.dart';
import 'listening/demo_adapters.dart';
import 'listening/listening_controller.dart';
import 'location/geolocator_location_source.dart';
import 'location/location_lab_screen.dart';
import 'network/http_listening_service.dart';
import 'speech/recorded_speech_engine.dart';
import 'speech/speech_lab_screen.dart';
import 'speech/system_recording_player.dart';
import 'speech/system_speech_engine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugRunEvent('app.started', {'platform': defaultTargetPlatform.name});

  final packageInfo = await PackageInfo.fromPlatform();
  final appVersion = '${packageInfo.version}+${packageInfo.buildNumber}';
  final supportDirectory = await getApplicationSupportDirectory();
  final speechEngine = SystemSpeechEngine(appVersion: appVersion);
  final locationSource = GeolocatorLocationSource();
  final listeningControls = await SystemListeningControls.create();
  final runtimeConfig = RuntimeConfig.fromEnvironment(debugBuild: kDebugMode);
  final misconfigured = runtimeConfig.problem;
  if (misconfigured != null) throw StateError(misconfigured);

  final storyService = runtimeConfig.usesApi
      ? HttpListeningService(baseUrl: runtimeConfig.apiBaseUri)
      : DemoStoryService();
  debugRunEvent('app.story_service', {
    'mode': runtimeConfig.usesApi ? 'api' : 'fixture',
    'base_url': runtimeConfig.usesApi ? runtimeConfig.apiBaseUrl : null,
  });
  final controller = ListeningController(
    locationSource: locationSource,
    storyService: storyService,
    speechEngine: RecordedSpeechEngine(
      phoneVoice: speechEngine,
      player: SystemRecordingPlayer(),
      directory: await getTemporaryDirectory(),
    ),
    audioInterruptionSource: SystemAudioInterruptionSource(),
    listeningControls: listeningControls,
    journeyStore: FileJourneyStore(
      File('${supportDirectory.path}/journey.json'),
    ),
  );
  // A journey the app was closed on comes back paused, for the traveller to
  // resume or end.
  await controller.restore();

  runApp(
    PassingPlacesApp(
      controller: controller,
      showOpening: true,
      speechLabBuilder: kDebugMode
          ? (_) => SpeechLabScreen(engine: speechEngine)
          : null,
      locationLabBuilder: kDebugMode
          ? (_) => LocationLabScreen(
              source: GeolocatorLocationSource(logLabel: 'location_lab'),
            )
          : null,
    ),
  );
}

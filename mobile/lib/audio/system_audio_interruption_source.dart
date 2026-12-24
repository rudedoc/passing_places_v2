import 'dart:async';

import 'package:audio_session/audio_session.dart';

import '../listening/listening_ports.dart';

class SystemAudioInterruptionSource implements AudioInterruptionSource {
  @override
  Stream<AudioInterruptionKind> get interruptions {
    late final StreamController<AudioInterruptionKind> controller;
    final subscriptions = <StreamSubscription<Object?>>[];
    var cancelled = false;

    controller = StreamController<AudioInterruptionKind>(
      onListen: () {
        unawaited(_attach(controller, subscriptions, () => cancelled));
      },
      onCancel: () async {
        cancelled = true;
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      },
    );
    return controller.stream;
  }

  Future<void> _attach(
    StreamController<AudioInterruptionKind> controller,
    List<StreamSubscription<Object?>> subscriptions,
    bool Function() isCancelled,
  ) async {
    try {
      final session = await AudioSession.instance;
      if (controller.isClosed || isCancelled()) return;
      subscriptions.add(
        session.interruptionEventStream.listen(
          (event) {
            if (controller.isClosed || isCancelled()) return;
            if (event.begin) {
              controller.add(switch (event.type) {
                AudioInterruptionType.pause => AudioInterruptionKind.pause,
                AudioInterruptionType.duck => AudioInterruptionKind.duck,
                AudioInterruptionType.unknown => AudioInterruptionKind.unknown,
              });
              return;
            }
            // The end of a duck needs nothing: a duck never paused anything.
            // Otherwise the system says whether speech may continue (iOS's
            // shouldResume) or something else now has the audio.
            if (event.type == AudioInterruptionType.duck) return;
            controller.add(
              event.type == AudioInterruptionType.pause
                  ? AudioInterruptionKind.endedResume
                  : AudioInterruptionKind.endedStay,
            );
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!controller.isClosed && !isCancelled()) {
              controller.addError(error, stackTrace);
            }
          },
        ),
      );
      subscriptions.add(
        session.becomingNoisyEventStream.listen(
          (_) {
            if (!controller.isClosed && !isCancelled()) {
              controller.add(AudioInterruptionKind.outputDisconnected);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!controller.isClosed && !isCancelled()) {
              controller.addError(error, stackTrace);
            }
          },
        ),
      );
    } catch (error, stackTrace) {
      if (!controller.isClosed && !isCancelled()) {
        controller.addError(error, stackTrace);
      }
    }
  }
}

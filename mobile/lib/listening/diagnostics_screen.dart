import 'package:flutter/material.dart';

import '../brand/opening.dart';
import '../location/story_pointer.dart';
import 'listening_controller.dart';
import 'listening_models.dart';

/// Renders the controller's diagnostics; opening or leaving it never touches
/// the session.
class DiagnosticsScreen extends StatelessWidget {
  const DiagnosticsScreen({required this.controller, super.key});

  final ListeningController controller;

  /// Null in builds where nobody signs in.

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Diagnostics')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final state = controller.state;
          final diagnostics = state.diagnostics;
          final observation = diagnostics.lastObservation;
          final placing = controller.state.currentStory?.placing;
          final pointer = StoryPointer.toward(
            controller.state.currentStory?.location,
            observation,
            now: DateTime.now(),
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                  child: Column(
                    children: [
                      _DiagnosticRow(
                        label: 'Journey',
                        value: state.pauseReason == null
                            ? state.phase.label
                            : '${state.phase.label} · ${state.pauseReason}',
                      ),
                      _DiagnosticRow(
                        label: 'Network',
                        value: diagnostics.networkStatus,
                      ),
                      _DiagnosticRow(
                        label: 'Location',
                        value: diagnostics.locationStatus,
                      ),
                      _DiagnosticRow(
                        label: 'Fix age',
                        value: observation == null
                            ? '—'
                            : _formatFixAge(observation.measuredAt),
                      ),
                      _DiagnosticRow(
                        label: 'Accuracy',
                        value: observation == null
                            ? '—'
                            : '${observation.accuracyMeters.round()} m',
                      ),
                      _DiagnosticRow(
                        label: 'Direction',
                        value: observation?.courseDegrees == null
                            ? 'Unavailable'
                            : '${observation!.courseDegrees!.round()}°',
                      ),
                      _DiagnosticRow(
                        label: 'Speed',
                        value: observation == null
                            ? '—'
                            : '${(observation.speedMetersPerSecond * 3.6).toStringAsFixed(1)} km/h',
                      ),
                      _DiagnosticRow(
                        label: 'Delivery',
                        value: diagnostics.deliveryId ?? '—',
                      ),
                      _DiagnosticRow(
                        label: 'Placed',
                        value: _formatPlacing(placing),
                      ),
                      _DiagnosticRow(
                        label: 'At issue',
                        value: _formatMeasured(placing),
                      ),
                      _DiagnosticRow(
                        label: 'Pointer',
                        value: _formatPointer(pointer),
                      ),
                      _DiagnosticRow(
                        label: 'Voice',
                        value: diagnostics.selectedVoice,
                      ),
                      if (diagnostics.locationError != null)
                        _DiagnosticRow(
                          label: 'Location error',
                          value: diagnostics.locationError!,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // The opening shows the contours; their data asks to be credited.
              Text(
                Opening.contoursCredit,
                key: const Key('contours-credit'),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: const Color(0xff7d766b), height: 1.45),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DiagnosticRow extends StatelessWidget {
  const _DiagnosticRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the server said about where the story is: the only part a cue may draw.
String _formatPlacing(StoryPlacing? placing) {
  final relation = placing?.relation;
  if (relation == null) return '—';
  final side = placing?.side;
  return side == null ? relation.name : '${relation.name} · ${side.name}';
}

/// What the server measured when it issued the story, for checking against
/// the road. Not a live direction.
String _formatMeasured(StoryPlacing? placing) {
  final distance = placing?.distanceMeters;
  if (placing == null || distance == null) return '—';
  final bearing = placing.relativeBearingDegrees;
  final lateral = placing.lateralMeters;
  if (bearing == null || lateral == null) {
    return '${distance.round()} m · no heading';
  }
  final side = bearing < 0 ? 'left' : 'right';
  return '${distance.round()} m · ${bearing.abs().round()}° $side · '
      '${lateral.round()} m off line';
}

/// Which way the story's mark is from the direction of travel right now.
String _formatPointer(StoryPointer? pointer) {
  if (pointer == null) return '—';
  final distance = '${pointer.distanceMeters.round()} m';
  if (pointer.aroundHere) return 'around here · $distance';
  final bearing = pointer.relativeBearingDegrees;
  final spread = pointer.spreadDegrees;
  if (bearing == null || spread == null) return '$distance · no heading';
  final side = bearing < 0 ? 'left' : 'right';
  return '${bearing.abs().round()}° $side ±${spread.round()}° · $distance';
}

String _formatFixAge(DateTime measuredAt) {
  final age = DateTime.now().difference(measuredAt);
  return '${age.isNegative ? 0 : age.inSeconds} s';
}

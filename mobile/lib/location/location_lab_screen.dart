import 'dart:async';

import 'package:flutter/material.dart';

import '../listening/listening_models.dart';
import 'geolocator_location_source.dart';

class LocationLabScreen extends StatefulWidget {
  const LocationLabScreen({required this.source, super.key});

  final GeolocatorLocationSource source;

  @override
  State<LocationLabScreen> createState() => _LocationLabScreenState();
}

class _LocationLabScreenState extends State<LocationLabScreen> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    unawaited(widget.source.inspect());
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.source.lastObservation != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    unawaited(widget.source.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Location lab')),
      body: ListenableBuilder(
        listenable: widget.source,
        builder: (context, _) {
          final observation = widget.source.lastObservation;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Text(
                'Foreground location probe',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Use the simulator Location menu or walk with a physical device. '
                'Unavailable measurements remain labelled instead of appearing '
                'as zero.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              _Section(
                title: 'Source',
                rows: [
                  _DataPoint('State', _phaseLabel(widget.source.phase)),
                  _DataPoint('Permission', widget.source.permissionStatus),
                  _DataPoint('Location Services', widget.source.serviceStatus),
                  _DataPoint(
                    'Updates received',
                    '${widget.source.updateCount}',
                  ),
                  _DataPoint(
                    'Latest error',
                    widget.source.lastError?.toString() ?? '—',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Section(title: 'Position', rows: _positionRows(observation)),
              const SizedBox(height: 16),
              _Section(title: 'Movement', rows: _movementRows(observation)),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.source.canStart
                          ? () => unawaited(_start())
                          : null,
                      child: const Text('Start probe'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: widget.source.isTracking
                          ? () => unawaited(widget.source.stop())
                          : null,
                      child: const Text('Stop probe'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _start() async {
    try {
      await widget.source.start(onObservation: (_) {}, onError: (_) {});
    } catch (_) {
      // The source exposes permission and platform errors in the panel.
    }
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<_DataPoint> rows;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final row in rows) _DataRow(point: row),
          ],
        ),
      ),
    );
  }
}

class _DataPoint {
  const _DataPoint(this.label, this.value);

  final String label;
  final String value;
}

class _DataRow extends StatelessWidget {
  const _DataRow({required this.point});

  final _DataPoint point;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              point.label,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: SelectableText(
              point.value,
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

List<_DataPoint> _positionRows(LocationObservation? observation) {
  if (observation == null) {
    return const [_DataPoint('Latest fix', 'Waiting for a position')];
  }

  final age = DateTime.now().difference(observation.measuredAt);
  return [
    _DataPoint('Measured at', observation.measuredAt.toIso8601String()),
    _DataPoint('Fix age', '${age.isNegative ? 0 : age.inSeconds} s'),
    _DataPoint('Latitude', observation.latitude.toStringAsFixed(7)),
    _DataPoint('Longitude', observation.longitude.toStringAsFixed(7)),
    _DataPoint(
      'Horizontal accuracy',
      _measurement(
        observation.accuracyMeters,
        reported: observation.hasAccuracy,
        unit: 'm',
      ),
    ),
    _DataPoint(
      'Altitude',
      _measurement(
        observation.altitudeMeters,
        reported: observation.hasAltitude,
        unit: 'm',
      ),
    ),
    _DataPoint(
      'Vertical accuracy',
      _measurement(
        observation.altitudeAccuracyMeters,
        reported: observation.hasAltitudeAccuracy,
        unit: 'm',
      ),
    ),
    _DataPoint('Floor', observation.floor?.toString() ?? 'Not reported'),
    _DataPoint('Simulated or mocked', observation.isMocked ? 'Yes' : 'No'),
  ];
}

List<_DataPoint> _movementRows(LocationObservation? observation) {
  if (observation == null) {
    return const [_DataPoint('Movement', 'Waiting for a position')];
  }

  return [
    _DataPoint(
      'Speed',
      _measurement(
        observation.speedMetersPerSecond,
        reported: observation.hasSpeed,
        unit: 'm/s',
      ),
    ),
    _DataPoint(
      'Speed in km/h',
      observation.hasSpeed
          ? '${(observation.speedMetersPerSecond * 3.6).toStringAsFixed(2)} km/h'
          : 'Not reported',
    ),
    _DataPoint(
      'Speed accuracy',
      _measurement(
        observation.speedAccuracyMetersPerSecond,
        reported: observation.hasSpeedAccuracy,
        unit: 'm/s',
      ),
    ),
    _DataPoint(
      'Raw course over ground',
      _measurement(
        observation.rawCourseDegrees,
        reported: observation.hasCourse,
        unit: '°',
      ),
    ),
    _DataPoint(
      'Course accuracy',
      _measurement(
        observation.courseAccuracyDegrees,
        reported: observation.hasCourseAccuracy,
        unit: '°',
      ),
    ),
    _DataPoint(
      'Course sent to decision service',
      observation.courseDegrees == null
          ? 'Unavailable (stationary or unmeasured)'
          : '${observation.courseDegrees!.toStringAsFixed(2)}°',
    ),
  ];
}

String _measurement(
  double value, {
  required bool reported,
  required String unit,
}) {
  final formatted = '${value.toStringAsFixed(2)} $unit';
  return reported ? formatted : '$formatted (not reported)';
}

String _phaseLabel(LocationTrackingPhase phase) => switch (phase) {
  LocationTrackingPhase.idle => 'Idle',
  LocationTrackingPhase.checking => 'Checking',
  LocationTrackingPhase.tracking => 'Tracking',
  LocationTrackingPhase.stopped => 'Stopped',
  LocationTrackingPhase.error => 'Error',
};

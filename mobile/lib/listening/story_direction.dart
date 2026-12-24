import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../location/story_pointer.dart';

/// A small dial beside the story's title: which way its place is from the
/// direction of travel, right now. Straight up is dead ahead.
///
/// It sits with the story rather than on the map. The map is north-up and
/// already shows where the place is; what it cannot show at a glance is "to
/// your left", and nothing is drawn over it.
///
/// It draws only what [StoryPointer] can stand over. The arrow is a wedge as
/// wide as the doubt about the place, so an exact site is a needle and a street
/// is a fan. Inside that doubt there is no direction, only "around here"; with
/// no trustworthy course (stopped at lights) there is a distance and no arrow.
class StoryDirection extends StatelessWidget {
  const StoryDirection({required this.pointer, required this.live, super.key});

  final StoryPointer pointer;

  /// The story is being spoken now: amber, as everything live is.
  final bool live;

  static const _amber = Color(0xffe0a63a);
  static const _heard = Color(0xffb98a6c);
  static const _ink = Color(0xffece7dd);
  static const _inkSecondary = Color(0xffaaa294);
  static const _hairline = Color(0xff4a453d);

  /// A needle is still something to see: an exact place gets at least this.
  static const _minimumHalfWidthDegrees = 9.0;

  @override
  Widget build(BuildContext context) {
    final color = live ? _amber : _heard;
    final bearing = pointer.relativeBearingDegrees;
    final spread = pointer.spreadDegrees;

    return Semantics(
      label: _description,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 60,
              height: 60,
              child: CustomPaint(
                key: const Key('story-direction-dial'),
                painter: _DialPainter(
                  color: color,
                  rim: _hairline,
                  tick: _inkSecondary,
                  aroundHere: pointer.aroundHere,
                  bearingDegrees: bearing,
                  halfWidthDegrees: spread == null
                      ? null
                      : math.max(spread, _minimumHalfWidthDegrees),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              pointer.aroundHere ? 'around here' : _distance,
              key: const Key('story-direction-distance'),
              style: const TextStyle(
                fontSize: 13,
                color: _ink,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Rounded as coarsely as a glance needs, and no finer than a fix is.
  String get _distance {
    final meters = pointer.distanceMeters;
    if (meters < 1000) return '${(meters / 10).round() * 10} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  /// For a screen reader, the direction as a clock face: geometry, not a claim
  /// about which side the place will be passed on.
  String get _description {
    if (pointer.aroundHere) return "The story's place is around here";
    final bearing = pointer.relativeBearingDegrees;
    if (bearing == null) {
      return "The story's place is $_distance away; direction unknown";
    }
    final hour = ((bearing % 360) / 30).round() % 12;
    return "The story's place is at ${hour == 0 ? 12 : hour} o'clock, $_distance away";
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.color,
    required this.rim,
    required this.tick,
    required this.aroundHere,
    required this.bearingDegrees,
    required this.halfWidthDegrees,
  });

  final Color color;
  final Color rim;
  final Color tick;
  final bool aroundHere;
  final double? bearingDegrees;
  final double? halfWidthDegrees;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = rim,
    );

    if (aroundHere) {
      // No direction to give: the traveller is inside the doubt about it.
      for (final share in const [0.62, 0.34]) {
        canvas.drawCircle(
          center,
          radius * share,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = color,
        );
      }
      canvas.drawCircle(center, 3, Paint()..color = color);
      return;
    }

    // The tick at the top is the direction of travel.
    canvas.drawLine(
      center.translate(0, -radius),
      center.translate(0, -radius + 7),
      Paint()
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = tick,
    );

    final bearing = bearingDegrees;
    final halfWidth = halfWidthDegrees;
    if (bearing == null || halfWidth == null) {
      canvas.drawCircle(center, 3, Paint()..color = tick);
      return;
    }

    // Canvas angles run clockwise from the x axis; bearings from straight up.
    final start = (bearing - halfWidth - 90) * math.pi / 180;
    final sweep = 2 * halfWidth * math.pi / 180;
    final wedge = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius - 4),
        start,
        sweep,
        false,
      )
      ..close();
    canvas.drawPath(wedge, Paint()..color = color.withValues(alpha: 0.9));
    canvas.drawCircle(center, 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.color != color ||
      old.aroundHere != aroundHere ||
      old.bearingDegrees != bearingDegrees ||
      old.halfWidthDegrees != halfWidthDegrees;
}

import 'dart:math' as math;

import '../listening/listening_models.dart';

/// A live pointer from the traveller to the mark of the story being told:
/// which way it is from the direction of travel, right now.
///
/// This is geometry, not judgement, which is why the app may work it out. The
/// spoken lead-in ("Coming up on your right") is the server's, and is a
/// prediction of the side the place will be passed on; the server sometimes
/// declines to make it. A pointer predicts nothing. It says where the mark is
/// from this fix and swings as the road turns, so a bend cannot make it wrong.
///
/// What it must not do is point more firmly than the evidence. The mark is a
/// circle ([StoryLocation.radiusMeters]; 0 only for an exact place), and the
/// fix has its own doubt, so:
///
/// * inside that doubt there is no direction at all: the place is around here;
/// * outside it, the direction is only as sharp as the circle looks from here,
///   and [spreadDegrees] is the half-width an arrow must be drawn with;
/// * with no trustworthy course there is no "your right": only a distance.
class StoryPointer {
  const StoryPointer._({
    required this.distanceMeters,
    required this.aroundHere,
    this.relativeBearingDegrees,
    this.spreadDegrees,
  });

  /// A fix older than this says where the traveller was, not where they are.
  static const maximumFixAge = Duration(seconds: 10);

  /// Returns null when there is nothing to point at or nothing to point from:
  /// no mark (the server placed nothing), no fix, or a stale one.
  static StoryPointer? toward(
    StoryLocation? mark,
    LocationObservation? fix, {
    required DateTime now,
  }) {
    if (mark == null || fix == null) return null;
    if (now.difference(fix.measuredAt) > maximumFixAge) return null;

    final distance = _distanceMeters(
      fix.latitude,
      fix.longitude,
      mark.latitude,
      mark.longitude,
    );
    final doubt = mark.radiusMeters + fix.accuracyMeters;
    if (distance <= doubt) {
      return StoryPointer._(distanceMeters: distance, aroundHere: true);
    }

    final course = fix.courseDegrees;
    if (course == null) {
      return StoryPointer._(distanceMeters: distance, aroundHere: false);
    }
    final bearing = _bearingDegrees(
      fix.latitude,
      fix.longitude,
      mark.latitude,
      mark.longitude,
    );
    return StoryPointer._(
      distanceMeters: distance,
      aroundHere: false,
      relativeBearingDegrees: _normalise(bearing - course),
      spreadDegrees: _degrees(math.asin(doubt / distance)),
    );
  }

  final double distanceMeters;

  /// The traveller is inside the doubt about where the place is. Nothing may be
  /// pointed at: show that the place is around here.
  final bool aroundHere;

  /// Which way the mark is from the direction of travel, -180 to 180, positive
  /// to the right. Null when [aroundHere] or when the course cannot be trusted.
  final double? relativeBearingDegrees;

  /// Half the angle the doubt about the place and the fix subtends from here.
  /// An arrow narrower than this claims more than is known.
  final double? spreadDegrees;

  bool get hasDirection => relativeBearingDegrees != null;

  static double _distanceMeters(
    double fromLatitude,
    double fromLongitude,
    double toLatitude,
    double toLongitude,
  ) {
    const earthRadiusMeters = 6371000.0;
    final latitudeDelta = _radians(toLatitude - fromLatitude);
    final longitudeDelta = _radians(toLongitude - fromLongitude);
    final haversine =
        math.pow(math.sin(latitudeDelta / 2), 2) +
        math.cos(_radians(fromLatitude)) *
            math.cos(_radians(toLatitude)) *
            math.pow(math.sin(longitudeDelta / 2), 2);
    return earthRadiusMeters *
        2 *
        math.asin(math.sqrt(haversine.clamp(0.0, 1.0)));
  }

  /// Initial great-circle bearing, the same measure the server uses.
  static double _bearingDegrees(
    double fromLatitude,
    double fromLongitude,
    double toLatitude,
    double toLongitude,
  ) {
    final from = _radians(fromLatitude);
    final to = _radians(toLatitude);
    final delta = _radians(toLongitude - fromLongitude);
    final y = math.sin(delta) * math.cos(to);
    final x =
        math.cos(from) * math.sin(to) -
        math.sin(from) * math.cos(to) * math.cos(delta);
    return (_degrees(math.atan2(y, x)) + 360) % 360;
  }

  static double _normalise(double degrees) => ((degrees + 540) % 360) - 180;
  static double _radians(double degrees) => degrees * math.pi / 180;
  static double _degrees(double radians) => radians * 180 / math.pi;
}

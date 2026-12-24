import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../listening/listening_models.dart';

/// Renders the controller's fixes; never starts its own location subscription.
class ListeningMap extends StatefulWidget {
  const ListeningMap({required this.state, this.tileProvider, super.key});

  final ListeningState state;
  final TileProvider? tileProvider;

  @override
  State<ListeningMap> createState() => _ListeningMapState();
}

class _ListeningMapState extends State<ListeningMap>
    with SingleTickerProviderStateMixin {
  static const _initialFollowZoom = 16.0;

  final _mapController = MapController();
  // The one animation on the map: the mark of the story being spoken pulses,
  // slowly, because amber means live. It is still once the story is heard.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final AppLifecycleListener _lifecycle;
  LocationObservation? _lastFix;
  bool _following = true;
  bool _foreground = true;
  bool _mapReady = false;
  bool _hasCentered = false;
  double _followZoom = _initialFollowZoom;
  double _cameraZoom = _initialFollowZoom;

  @override
  void initState() {
    super.initState();
    _rememberFix();
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _foreground = state == AppLifecycleState.resumed;
        // Keep the camera still while locked so new fixes don't fetch unseen tiles.
        if (_foreground) _followLocation();
        _syncPulse();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  /// Pulses only for a marked story that is being spoken, on a visible screen,
  /// for a traveller who has not asked the system to reduce motion.
  void _syncPulse() {
    final wanted =
        _framedStory(widget.state) != null &&
        _foreground &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (wanted && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!wanted && (_pulse.isAnimating || _pulse.value != 0)) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didUpdateWidget(covariant ListeningMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hasNewFix = _rememberFix();
    final framingChanged = !identical(
      _framedStory(oldWidget.state),
      _framedStory(widget.state),
    );
    if (hasNewFix || framingChanged) _followLocation();
    _syncPulse();
  }

  /// The story the camera keeps in view with the traveller: only the one being
  /// spoken, and only when the server placed it.
  StoryLocation? _framedStory(ListeningState state) =>
      state.phase == ListeningPhase.speaking
      ? state.currentStory?.location
      : null;

  bool _rememberFix() {
    final fix = widget.state.diagnostics.lastObservation;
    if (fix == null ||
        identical(fix, _lastFix) ||
        !fix.latitude.isFinite ||
        !fix.longitude.isFinite ||
        fix.latitude.abs() > 90 ||
        fix.longitude.abs() > 180 ||
        (_lastFix != null && fix.measuredAt.isBefore(_lastFix!.measuredAt))) {
      return false;
    }
    _lastFix = fix;
    return true;
  }

  void _followLocation() {
    final fix = _lastFix;
    if (!_mapReady || !_foreground || !_following || fix == null) return;
    final traveller = LatLng(fix.latitude, fix.longitude);
    final story = _framedStory(widget.state);
    if (story == null) {
      _mapController.move(traveller, _followZoom);
    } else {
      // Whole zoom levels keep the framing steady while the traveller moves.
      _mapController.fitCamera(
        CameraFit.coordinates(
          coordinates: [traveller, ..._extent(story)],
          padding: const EdgeInsets.fromLTRB(40, 56, 40, 64),
          maxZoom: _followZoom,
          minZoom: 10,
          forceIntegerZoomLevel: true,
        ),
      );
    }
    _cameraZoom = _mapController.camera.zoom;
    _hasCentered = true;
  }

  List<LatLng> _extent(StoryLocation story) {
    final center = LatLng(story.latitude, story.longitude);
    if (story.isExact) return [center];
    const distance = Distance();
    return [
      for (final bearing in const [0, 90, 180, 270])
        distance.offset(center, story.radiusMeters, bearing),
    ];
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _pulse.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fix = _lastFix;
    final point = fix == null ? null : LatLng(fix.latitude, fix.longitude);
    final fresh =
        (widget.state.isRunning || widget.state.holdsLocation) &&
        widget.state.diagnostics.locationError == null &&
        fix != null &&
        DateTime.now().difference(fix.measuredAt) <=
            const Duration(seconds: 15);
    final markerColor = fresh
        ? const Color(0xff1f6f4f)
        : const Color(0xff625d54);
    final story = widget.state.currentStory?.location;
    final storyPoint = story == null
        ? null
        : LatLng(story.latitude, story.longitude);
    // Amber is the narration speaking now; a heard story fades to brown.
    final storyColor = widget.state.phase == ListeningPhase.speaking
        ? const Color(0xffc8922e)
        : const Color(0xff7a4d33);

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        key: const Key('listening-map'),
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: point ?? const LatLng(53.4, -8),
              initialZoom: point == null ? 6 : 16,
              minZoom: 3,
              maxZoom: 19,
              backgroundColor: const Color(0xffd9d3c6),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () {
                _mapReady = true;
                // Covers a fix or a spoken story that arrived before the map.
                _followLocation();
              },
              onPositionChanged: (camera, hasGesture) {
                if (!hasGesture) return;
                // A pinch chooses the zoom to follow at; a pan alone keeps it,
                // even when the camera had zoomed out to frame a story.
                if (_hasCentered && (camera.zoom - _cameraZoom).abs() > 0.01) {
                  _followZoom = camera.zoom;
                }
                if (_following) setState(() => _following = false);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'app.passingplaces.mobile',
                tileProvider: widget.tileProvider,
                maxNativeZoom: 19,
                // Failed tiles leave the location overlay usable while offline.
                errorTileCallback: (_, _, _) {},
              ),
              // An area has no centre dot: the story lies somewhere within it.
              // Its size is the claim, so it never changes; the fill breathes.
              if (story != null && storyPoint != null && !story.isExact)
                Semantics(
                  label: 'The story is somewhere within this circle',
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) => CircleLayer(
                      key: const Key('story-area'),
                      circles: [
                        CircleMarker(
                          point: storyPoint,
                          radius: story.radiusMeters,
                          useRadiusInMeter: true,
                          color: storyColor.withValues(
                            alpha: 0.16 + 0.16 * _breath(_pulse.value),
                          ),
                          borderColor: storyColor.withValues(alpha: 0.9),
                          borderStrokeWidth: 3,
                        ),
                      ],
                    ),
                  ),
                ),
              if (story != null && storyPoint != null && story.isExact)
                MarkerLayer(
                  key: const Key('story-point'),
                  markers: [
                    Marker(
                      point: storyPoint,
                      width: _StoryDot.extent,
                      height: _StoryDot.extent,
                      child: Semantics(
                        label: 'The story is at this spot',
                        child: _StoryDot(pulse: _pulse, color: storyColor),
                      ),
                    ),
                  ],
                ),
              if (point != null && fix != null) ...[
                if (fix.hasAccuracy &&
                    fix.accuracyMeters.isFinite &&
                    fix.accuracyMeters >= 0)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: point,
                        radius: fix.accuracyMeters,
                        useRadiusInMeter: true,
                        color: markerColor.withValues(alpha: 0.12),
                        borderColor: markerColor.withValues(alpha: 0.4),
                        borderStrokeWidth: 1,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: point,
                      width: 24,
                      height: 24,
                      child: Semantics(
                        label: fresh
                            ? 'Your current location'
                            : 'Your last known location',
                        child: Container(
                          key: const Key('current-location-marker'),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            // Nothing is written over the map, so the dot
                            // alone says when it is not the present position:
                            // live is filled, old or stopped is a hollow ring.
                            color: fresh
                                ? markerColor
                                : const Color(0xffece7dd),
                            border: Border.all(
                              color: fresh ? Colors.white : markerColor,
                              width: 3,
                            ),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          Positioned(
            top: 6,
            right: 6,
            child: IconButton.filled(
              key: const Key('recenter-map'),
              tooltip: 'Recenter on your location',
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xff1d1b18),
                foregroundColor: const Color(0xff8ab9a8),
                disabledBackgroundColor: const Color(0xff1d1b18),
                minimumSize: const Size(48, 48),
              ),
              onPressed: fix == null
                  ? null
                  : () {
                      setState(() => _following = true);
                      _followLocation();
                    },
              icon: Icon(
                _following ? Icons.my_location : Icons.location_searching,
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Align(
              alignment: Alignment.bottomRight,
              child: Material(
                color: const Color(0xff1d1b18),
                child: InkWell(
                  onTap: () => unawaited(
                    launchUrl(
                      Uri.parse('https://www.openstreetmap.org/copyright'),
                    ),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 11, color: Color(0xffece7dd)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 0 at rest, 1 at the top of the breath, and back: a slow sine.
double _breath(double t) => (1 - math.cos(2 * math.pi * t)) / 2;

/// The mark of an exact place: a solid dot, since that is what exact means,
/// larger than the traveller's so it reads as the subject. While its story is
/// spoken a ring leaves it and fades, a ping rather than an area: the dot
/// itself never moves or changes size.
class _StoryDot extends StatelessWidget {
  const _StoryDot({required this.pulse, required this.color});

  static const extent = 76.0;
  static const _dot = 26.0;

  final Animation<double> pulse;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        AnimatedBuilder(
          animation: pulse,
          builder: (context, _) {
            // It grows quickly and then slows, but fades evenly, so it is
            // still readable against parkland green most of the way out.
            final size =
                _dot + (extent - _dot) * Curves.easeOut.transform(pulse.value);
            final fade = 1 - pulse.value;
            return Container(
              key: const Key('story-point-ring'),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.32 * fade),
                border: Border.all(
                  color: color.withValues(alpha: fade),
                  width: 3,
                ),
              ),
            );
          },
        ),
        Container(
          key: const Key('story-point-dot'),
          width: _dot,
          height: _dot,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: const Color(0xff201e1b), width: 2.5),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 5)],
          ),
          child: const Icon(
            Icons.auto_stories,
            size: 13,
            color: Color(0xff201e1b),
          ),
        ),
      ],
    );
  }
}

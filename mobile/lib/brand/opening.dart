import 'dart:async';

import 'package:flutter/material.dart';

/// The app's opening: the compass rose over the contours of Connemara, the
/// name beneath it, then the app. About two seconds, once, on a cold start.
///
/// It begins on the frame the operating system's launch screen was showing
/// (the emblem, [emblemSize] across, centred on the night ground), so the
/// launch screen hands over to it without a seam, and everything moves out of
/// that: the contours come up and drift closer, as a road does; the rose rises
/// to make room; the name arrives; and the whole lifts away from the app, which
/// has been building underneath.
///
/// For anyone who has asked the system to reduce motion nothing moves or
/// scales: the same things fade in and out, sooner.
///
/// The images are drawn by `script/generate_compass.rb` from the website's
/// compass.svg and contours.svg.
class Opening extends StatefulWidget {
  const Opening({required this.onDone, this.holdFirstFrame = false, super.key});

  /// Called once, when the opening has faded away and can be removed.
  final VoidCallback onDone;

  /// Keep the launch screen up until the emblem has decoded, so there is no
  /// blank beat between the launch screen and this. Only the real app does
  /// this; it is bounded by [_imageWait], so the app can never hang on it.
  final bool holdFirstFrame;

  /// The credit the contours' data asks for wherever they are shown, in the
  /// website's words. The opening is too brief to carry it, so the app shows it
  /// where its other particulars are: the diagnostics page.
  static const contoursCredit =
      'Contours of Connemara, adapted from Mapzen Terrain Tiles. Produced using '
      'Copernicus data and information funded by the European Union — EU-DEM '
      'layers. SRTM data courtesy of the U.S. Geological Survey.';

  static const emblem = 'assets/brand/emblem.png';
  static const contours = 'assets/brand/contours.png';
  static const emblemSize = 120.0;

  static const duration = Duration(milliseconds: 2200);
  static const reducedDuration = Duration(milliseconds: 1400);
  static const _imageWait = Duration(milliseconds: 400);

  /// From this point the opening is leaving: touches pass through to the app.
  static const leaving = 0.74;

  static const _ground = Color(0xff151412);
  static const _ink = Color(0xffece7dd);
  // DESIGN.md's contour ochre, night value.
  static const _ochre = Color(0xffa8804f);

  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  bool _prepared = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    if (widget.holdFirstFrame) WidgetsBinding.instance.deferFirstFrame();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prepared) return;
    _prepared = true;
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _controller.duration = _reduceMotion
        ? Opening.reducedDuration
        : Opening.duration;
    unawaited(_begin());
  }

  Future<void> _begin() async {
    try {
      await Future.wait([
        precacheImage(const AssetImage(Opening.emblem), context),
        precacheImage(const AssetImage(Opening.contours), context),
      ]).timeout(Opening._imageWait);
    } on Object {
      // A slow or failed decode costs the polish, never the launch.
    } finally {
      if (widget.holdFirstFrame) WidgetsBinding.instance.allowFirstFrame();
    }
    if (mounted) unawaited(_controller.forward());
  }

  /// A touch is a traveller in a hurry: go straight to leaving.
  void _skip() {
    if (_controller.value < Opening.leaving) {
      _controller.value = Opening.leaving;
      unawaited(_controller.forward());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static double _span(double t, double from, double to, Curve curve) =>
      curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final wordmark = Theme.of(context).textTheme.headlineSmall?.copyWith(
      color: Opening._ink,
      fontSize: 30,
      letterSpacing: 0.2,
      // Above the Navigator there is no Material to give text a style.
      decoration: TextDecoration.none,
    );

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final moving = !_reduceMotion;
        final arriving = _span(t, 0.0, 0.42, Curves.easeOut);
        final rising = _span(t, 0.11, 0.46, Curves.easeInOutCubic);
        final naming = _span(t, 0.20, 0.54, Curves.easeOut);
        final leaving = _span(t, Opening.leaving, 1.0, Curves.easeIn);

        return IgnorePointer(
          ignoring: t >= Opening.leaving,
          child: BlockSemantics(
            blocking: t < Opening.leaving,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: Opacity(
                opacity: 1 - leaving,
                child: ColoredBox(
                  key: const Key('opening'),
                  color: Opening._ground,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // The land, faint, coming closer for as long as it shows.
                      Opacity(
                        opacity: 0.34 * arriving,
                        child: Transform.scale(
                          scale: moving ? 1.0 + 0.09 * t : 1.0,
                          child: const Image(
                            key: Key('opening-contours'),
                            image: AssetImage(Opening.contours),
                            fit: BoxFit.cover,
                            color: Opening._ochre,
                            colorBlendMode: BlendMode.srcIn,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                      Transform.scale(
                        scale: moving ? 1.0 + 0.05 * leaving : 1.0,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Transform.translate(
                              offset: Offset(0, moving ? -34 * rising : 0),
                              child: const Image(
                                key: Key('opening-emblem'),
                                image: AssetImage(Opening.emblem),
                                width: Opening.emblemSize,
                                height: Opening.emblemSize,
                                excludeFromSemantics: true,
                              ),
                            ),
                            Transform.translate(
                              offset: Offset(
                                0,
                                moving
                                    ? 62 + 12 * (1 - naming)
                                    : Opening.emblemSize / 2 + 30,
                              ),
                              child: Opacity(
                                opacity: naming,
                                child: Text(
                                  'Passing Places',
                                  key: const Key('opening-wordmark'),
                                  style: wordmark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

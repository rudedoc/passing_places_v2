import 'package:flutter/widgets.dart';

/// The Passing Places compass rose, the same drawing as the website's.
///
/// It is not drawn here: `script/generate_compass.rb` renders it, with the
/// web's icons, the home-screen icon and the launch image, from one
/// construction, so the app and the site cannot drift apart. This is the
/// bolder rose made for small sizes; its white keyline keeps it clear of the
/// app's dark ground, as it does of dark browser chrome.
class BrandMark extends StatelessWidget {
  const BrandMark({this.size = 30, super.key});

  static const asset = 'assets/brand/compass.png';

  final double size;

  @override
  Widget build(BuildContext context) {
    // Decorative beside the wordmark, which names the app.
    return ExcludeSemantics(
      child: Image.asset(
        asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

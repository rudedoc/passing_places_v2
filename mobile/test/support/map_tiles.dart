import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// Widget tests exercise the real map without network or cache plugins.
class TestTileProvider extends TileProvider {
  static final _image = MemoryImage(TileProvider.transparentImage);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _image;
}

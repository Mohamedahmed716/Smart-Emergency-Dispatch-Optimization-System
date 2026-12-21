import 'dart:convert';

import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

// Base 64 encoded 256x256 white tile, matching flutter_map's own tests.
const _whiteTile =
    'iVBORw0KGgoAAAANSUhEUgAAAQAAAAEAAQMAAABmvDolAAAAAXNSR0IB2cksfwAAAAlwSFlzAAALEwAACxMBAJqcGAAAAANQTFRF////p8QbyAAAAB9JREFUeJztwQENAAAAwqD3T20ON6AAAAAAAAAAAL4NIQAAAfFnIe4AAAAASUVORK5CYII=';
final MemoryImage _whiteTileImage = MemoryImage(base64Decode(_whiteTile));

/// Tile provider that serves a tile from memory instead of the network.
class FakeTileProvider extends TileProvider {
  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => _whiteTileImage;
}

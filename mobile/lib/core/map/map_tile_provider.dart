import 'package:flutter_map/flutter_map.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'generated/map_tile_provider.g.dart';

/// Tile source shared by every map; tests override it with a fake provider.
@riverpod
TileProvider mapTileProvider(Ref ref) => NetworkTileProvider();

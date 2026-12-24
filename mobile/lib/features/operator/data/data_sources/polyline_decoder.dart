import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';

/// Decodes an encoded polyline (the geometry format OpenRouteService
/// returns by default: latitude/longitude deltas scaled by 1e5).
List<GeoPoint> decodePolyline(String encoded) {
  final points = <GeoPoint>[];
  var index = 0;
  var latitude = 0;
  var longitude = 0;

  int readDelta() {
    var result = 0;
    var shift = 0;
    while (true) {
      if (index >= encoded.length) {
        throw FormatException('Truncated encoded polyline: $encoded');
      }
      final byte = encoded.codeUnitAt(index++) - 63;
      if (byte < 0 || byte > 63) {
        throw FormatException('Invalid character in encoded polyline');
      }
      result |= (byte & 0x1f) << shift;
      shift += 5;
      if (byte < 0x20) break;
    }
    return (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
  }

  while (index < encoded.length) {
    latitude += readDelta();
    longitude += readDelta();
    points.add(GeoPoint(latitude: latitude / 1e5, longitude: longitude / 1e5));
  }
  return points;
}

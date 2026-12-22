import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/data/data_sources/polyline_decoder.dart';

/// The first route of an OpenRouteService directions response:
/// `routes[0].geometry` (encoded polyline) and
/// `routes[0].summary.{distance,duration}` (meters and seconds).
final class OrsRouteDto {
  const OrsRouteDto({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  factory OrsRouteDto.fromJson(Map<String, Object?> json) {
    final routes = json['routes'];
    if (routes is! List || routes.isEmpty) {
      throw const FormatException('ORS response has no routes');
    }
    final route = routes.first;
    if (route is! Map) {
      throw const FormatException('ORS route is not an object');
    }
    final geometry = route['geometry'];
    if (geometry is! String || geometry.isEmpty) {
      throw const FormatException('ORS route geometry is missing');
    }
    final summary = route['summary'];
    if (summary is! Map) {
      throw const FormatException('ORS route summary is missing');
    }
    final distance = summary['distance'];
    final duration = summary['duration'];
    if (distance is! num || duration is! num) {
      throw const FormatException('ORS route summary is malformed');
    }
    return OrsRouteDto(
      points: decodePolyline(geometry),
      distanceMeters: distance.toDouble(),
      durationSeconds: duration.toDouble(),
    );
  }

  final List<GeoPoint> points;
  final double distanceMeters;
  final double durationSeconds;
}

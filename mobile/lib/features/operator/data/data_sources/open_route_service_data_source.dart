import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/ors_route_dto.dart';

/// Talks to OpenRouteService directions.
///
/// The Dio client used here is separate from the backend client: it has
/// no auth interceptor, so the backend token is never sent to ORS, and
/// the ORS key below is never sent to the backend. The endpoint host
/// moved to api.heigit.org in 2026; the request/response contract is
/// unchanged from the old api.openrouteservice.org v2 API.
class OpenRouteServiceDataSource {
  const OpenRouteServiceDataSource(this._dio, this._apiKey);

  final Dio _dio;
  final String _apiKey;

  Future<OrsRouteDto> getRoute({
    required GeoPoint from,
    required GeoPoint to,
  }) async {
    final response = await _dio.post<Map<String, Object?>>(
      '/v2/directions/driving-car',
      data: {
        'coordinates': [
          [from.longitude, from.latitude],
          [to.longitude, to.latitude],
        ],
      },
      options: Options(headers: {'Authorization': _apiKey}),
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from ORS directions');
    }
    return OrsRouteDto.fromJson(data);
  }
}

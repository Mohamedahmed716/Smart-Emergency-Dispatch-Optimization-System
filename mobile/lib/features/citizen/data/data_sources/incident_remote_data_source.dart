import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_dto.dart';
import 'package:smart_dispatch_mobile/features/citizen/data/dtos/incident_page_dto.dart';

class IncidentRemoteDataSource {
  const IncidentRemoteDataSource(this._dio);

  final Dio _dio;

  Future<IncidentDto> report({
    required double lat,
    required double lng,
    required int severity,
    required String description,
  }) async {
    final response = await _dio.post<Map<String, Object?>>(
      '/api/incidents',
      data: {
        'lat': lat,
        'lng': lng,
        'severity': severity,
        'description': description,
      },
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from /api/incidents');
    }
    return IncidentDto.fromJson(data);
  }

  Future<IncidentPageDto> getMine({
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    final response = await _dio.get<Map<String, Object?>>(
      '/api/incidents/mine',
      queryParameters: {'page': page, 'limit': limit, 'status': ?status},
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from /api/incidents/mine');
    }
    return IncidentPageDto.fromJson(data);
  }

  Future<IncidentDto> getById(int id) async {
    final response = await _dio.get<Map<String, Object?>>('/api/incidents/$id');
    final data = response.data;
    if (data == null) {
      throw FormatException('Empty response from /api/incidents/$id');
    }
    return IncidentDto.fromJson(data);
  }
}

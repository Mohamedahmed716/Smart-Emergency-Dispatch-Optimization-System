import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/assignment_dto.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/assignment_page_dto.dart';

class AssignmentRemoteDataSource {
  const AssignmentRemoteDataSource(this._dio);

  final Dio _dio;

  /// Returns null when the operator is idle: the server answers 204
  /// with no body, which is an expected absence, not an error.
  Future<AssignmentDto?> getActive() async {
    final response = await _dio.get<Map<String, Object?>>(
      '/api/assignments/active',
    );
    if (response.statusCode == 204) return null;
    final data = response.data;
    if (data == null) {
      throw const FormatException(
        'Empty response from /api/assignments/active',
      );
    }
    return AssignmentDto.fromJson(data);
  }

  Future<AssignmentPageDto> getMine({
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    final response = await _dio.get<Map<String, Object?>>(
      '/api/assignments/mine',
      queryParameters: {'page': page, 'limit': limit, 'status': ?status},
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from /api/assignments/mine');
    }
    return AssignmentPageDto.fromJson(data);
  }

  Future<AssignmentDto> arrive(int id) => _patch('/api/assignments/$id/arrive');

  Future<AssignmentDto> resolve(int id) =>
      _patch('/api/assignments/$id/resolve');

  Future<AssignmentDto> _patch(String path) async {
    final response = await _dio.patch<Map<String, Object?>>(path);
    final data = response.data;
    if (data == null) {
      throw FormatException('Empty response from $path');
    }
    return AssignmentDto.fromJson(data);
  }
}

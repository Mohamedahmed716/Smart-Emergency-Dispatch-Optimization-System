import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/assignment_dto.dart';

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
}

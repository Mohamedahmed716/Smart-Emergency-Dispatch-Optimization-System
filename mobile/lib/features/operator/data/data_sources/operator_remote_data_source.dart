import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/features/operator/data/dtos/operator_dto.dart';

class OperatorRemoteDataSource {
  const OperatorRemoteDataSource(this._dio);

  final Dio _dio;

  Future<OperatorDto> getMe() async {
    final response = await _dio.get<Map<String, Object?>>('/api/operators/me');
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from /api/operators/me');
    }
    return OperatorDto.fromJson(data);
  }

  Future<OperatorDto> setStatus(String status) async {
    final response = await _dio.patch<Map<String, Object?>>(
      '/api/operators/me/status',
      data: {'status': status},
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException(
        'Empty response from /api/operators/me/status',
      );
    }
    return OperatorDto.fromJson(data);
  }

  Future<void> sendLocation({required double lat, required double lng}) =>
      _dio.patch<void>(
        '/api/operators/me/location',
        data: {'lat': lat, 'lng': lng},
      );
}

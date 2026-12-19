import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/user_dto.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._dio);

  final Dio _dio;

  Future<UserDto> currentUser() async {
    final response = await _dio.get<Map<String, Object?>>('/api/auth/me');
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from /api/auth/me');
    }
    return UserDto.fromJson(data);
  }

  Future<void> signOut() async {
    await _dio.post<void>('/api/auth/logout');
  }
}

import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/auth_response_dto.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/user_dto.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._dio);

  final Dio _dio;

  Future<AuthResponseDto> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, Object?>>(
      '/api/auth/login',
      data: {'email': email, 'password': password},
      options: Options(extra: {'public': true}),
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from /api/auth/login');
    }
    return AuthResponseDto.fromJson(data);
  }

  Future<AuthResponseDto> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final response = await _dio.post<Map<String, Object?>>(
      '/api/auth/register',
      data: {
        'name': name,
        'email': email,
        'password': password,
        'role': _roleToApi(role),
      },
      options: Options(extra: {'public': true}),
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from /api/auth/register');
    }
    return AuthResponseDto.fromJson(data);
  }

  Future<UserDto> currentUser() async {
    final response = await _dio.get<Map<String, Object?>>('/api/auth/me');
    final data = response.data;
    if (data == null) {
      throw const FormatException('Empty response from /api/auth/me');
    }
    return UserDto.fromJson(data);
  }

  Future<void> signOut({String? token}) async {
    await _dio.post<void>(
      '/api/auth/logout',
      options: token == null || token.isEmpty
          ? null
          : Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }
}

String _roleToApi(UserRole role) => switch (role) {
  UserRole.citizen => 'citizen',
  UserRole.operator => 'operator',
  UserRole.admin => 'admin',
};

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/user_dto.dart';
import 'package:smart_dispatch_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';

class MockAuthRemoteDataSource extends Mock implements AuthRemoteDataSource {}

class _InMemoryTokenStore implements TokenStore {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> save(String value) async => token = value;

  @override
  Future<void> clear() async => token = null;
}

UserDto _dto(String role) => UserDto(
  id: 1,
  name: 'Sara',
  email: 'sara@test.com',
  role: role,
  createdAt: DateTime.utc(2026, 12, 18),
);

DioException _httpError(int statusCode, String code) {
  final options = RequestOptions(path: '/api/auth/me');
  return DioException(
    type: DioExceptionType.badResponse,
    requestOptions: options,
    response: Response(
      statusCode: statusCode,
      data: {
        'error': {'code': code, 'message': 'server message'},
      },
      requestOptions: options,
    ),
  );
}

void main() {
  late MockAuthRemoteDataSource remote;
  late _InMemoryTokenStore store;
  late AuthRepositoryImpl repository;

  setUp(() {
    remote = MockAuthRemoteDataSource();
    store = _InMemoryTokenStore();
    repository = AuthRepositoryImpl(remote, store);
  });

  test('returns null when no token is stored', () async {
    expect(await repository.restoreSession(), isNull);
    verifyNever(() => remote.currentUser());
  });

  test('loads the current user when a token is stored', () async {
    store.token = 'jwt-token';
    when(() => remote.currentUser()).thenAnswer((_) async => _dto('citizen'));

    final user = await repository.restoreSession();

    expect(user?.role, UserRole.citizen);
    expect(user?.email, 'sara@test.com');
  });

  test('maps a 401 to an unauthorized failure', () async {
    store.token = 'expired';
    when(() => remote.currentUser())
        .thenAnswer((_) async => throw _httpError(401, 'INVALID_TOKEN'));

    await expectLater(
      repository.restoreSession(),
      throwsA(isA<UnauthorizedFailure>()),
    );
  });

  test('maps a 409 to a conflict failure with the server code', () async {
    when(() => remote.signOut())
        .thenAnswer((_) async => throw _httpError(409, 'STATE_CONFLICT'));

    await expectLater(
      repository.signOut(),
      throwsA(
        isA<ConflictFailure>().having(
          (failure) => failure.serverCode,
          'serverCode',
          'STATE_CONFLICT',
        ),
      ),
    );
    expect(store.token, isNull);
  });

  test('clears the token even when sign-out cannot reach the server', () async {
    store.token = 'jwt-token';
    when(() => remote.signOut()).thenAnswer(
      (_) async => throw DioException.connectionError(
        requestOptions: RequestOptions(path: '/api/auth/logout'),
        reason: 'offline',
      ),
    );

    await expectLater(
      repository.signOut(),
      throwsA(isA<NoConnectionFailure>()),
    );

    expect(store.token, isNull);
  });
}

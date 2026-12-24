import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/auth_response_dto.dart';
import 'package:smart_dispatch_mobile/features/auth/data/dtos/user_dto.dart';
import 'package:smart_dispatch_mobile/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';

class MockAuthRemoteDataSource extends Mock implements AuthRemoteDataSource {}

class _InMemoryTokenStore implements TokenStore {
  String? token;
  int saveCalls = 0;
  int clearCalls = 0;
  Object? readError;
  Object? clearError;

  @override
  Future<String?> read() async {
    if (readError != null) throw readError!;
    return token;
  }

  @override
  Future<void> save(String value) async {
    saveCalls++;
    token = value;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    if (clearError != null) throw clearError!;
    token = null;
  }
}

UserDto _userDto(String role) => UserDto(
  id: 1,
  name: 'Sara',
  email: 'sara@test.com',
  role: role,
  createdAt: DateTime.utc(2026, 12, 18),
);

AuthResponseDto _authResponse(String role) =>
    AuthResponseDto(token: 'jwt-token', user: _userDto(role));

DioException _httpError(int statusCode, String code, {String path = '/api'}) {
  final options = RequestOptions(path: path);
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
  setUpAll(() {
    registerFallbackValue(UserRole.citizen);
    registerFallbackValue('');
  });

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
    when(() => remote.currentUser())
        .thenAnswer((_) async => _userDto('citizen'));

    final user = await repository.restoreSession();

    expect(user?.role, UserRole.citizen);
    expect(user?.email, 'sara@test.com');
  });

  test('maps a 401 to an unauthorized failure', () async {
    store.token = 'expired';
    when(() => remote.currentUser()).thenAnswer(
      (_) async => throw _httpError(401, 'INVALID_TOKEN', path: '/api/auth/me'),
    );

    await expectLater(
      repository.restoreSession(),
      throwsA(isA<UnauthorizedFailure>()),
    );
  });

  test('clears the token even when sign-out cannot reach the server', () async {
    store.token = 'jwt-token';
    when(() => remote.signOut(token: 'jwt-token')).thenAnswer(
      (_) async => throw DioException.connectionError(
        requestOptions: RequestOptions(path: '/api/auth/logout'),
        reason: 'offline',
      ),
    );

    await expectLater(repository.signOut(), completes);

    expect(store.token, isNull);
  });

  test('clears the token even when server logout returns 401', () async {
    store.token = 'jwt-token';
    when(() => remote.signOut(token: 'jwt-token')).thenAnswer(
      (_) async =>
          throw _httpError(401, 'INVALID_TOKEN', path: '/api/auth/logout'),
    );

    await expectLater(repository.signOut(), completes);

    expect(store.token, isNull);
  });

  test('sends the original stored token to the server on sign-out', () async {
    store.token = 'jwt-token';
    when(() => remote.signOut(token: 'jwt-token')).thenAnswer((_) async {});

    await repository.signOut();

    verify(() => remote.signOut(token: 'jwt-token')).called(1);
    expect(store.token, isNull);
  });

  test('does not call server logout when no token is stored', () async {
    await repository.signOut();

    verifyNever(() => remote.signOut(token: any(named: 'token')));
    expect(store.clearCalls, 1);
  });

  test('sign-out clears storage even when reading the token throws', () async {
    store.token = 'jwt-token';
    store.readError = StateError('read failure');

    await expectLater(repository.signOut(), completes);

    expect(store.clearCalls, 1);
  });

  test('sign-out catches clear failure and completes locally', () async {
    store.token = 'jwt-token';
    store.clearError = StateError('clear failure');

    await expectLater(repository.signOut(), completes);

    expect(store.clearCalls, 1);
  });

  test(
    'signIn saves the token only after a parsed successful response',
    () async {
      when(() => remote.signIn(email: 'sara@test.com', password: 'secret12'))
          .thenAnswer((_) async => _authResponse('citizen'));

      final user = await repository.signIn(
        email: 'sara@test.com',
        password: 'secret12',
      );

      expect(user.role, UserRole.citizen);
      expect(store.token, 'jwt-token');
      expect(store.saveCalls, 1);
    },
  );

  test('signIn maps INVALID_CREDENTIALS and does not save a token', () async {
    store.token = 'existing-token';
    when(
      () => remote.signIn(email: 'sara@test.com', password: 'wrongpass'),
    ).thenAnswer(
      (_) async =>
          throw _httpError(401, 'INVALID_CREDENTIALS', path: '/api/auth/login'),
    );

    await expectLater(
      repository.signIn(email: 'sara@test.com', password: 'wrongpass'),
      throwsA(isA<InvalidCredentialsFailure>()),
    );
    expect(store.token, 'existing-token');
    expect(store.saveCalls, 0);
  });

  test('signIn maps malformed DTO response to serialization failure and does not save', () async {
    store.token = 'existing-token';
    when(() => remote.signIn(email: 'sara@test.com', password: 'secret12'))
        .thenAnswer(
          (_) async => AuthResponseDto(
            token: 'new-token',
            user: UserDto(
              id: 1,
              name: 'Sara',
              email: 'sara@test.com',
              role: 'dispatcher',
              createdAt: DateTime.utc(2026, 12, 18),
            ),
          ),
        );

    await expectLater(
      repository.signIn(email: 'sara@test.com', password: 'secret12'),
      throwsA(isA<SerializationFailure>()),
    );
    expect(store.token, 'existing-token');
    expect(store.saveCalls, 0);
  });

  test(
    'signUp saves the token only after a parsed successful response',
    () async {
      when(
        () => remote.signUp(
          name: 'Sara',
          email: 'sara@test.com',
          password: 'secret12',
          role: UserRole.citizen,
        ),
      ).thenAnswer((_) async => _authResponse('citizen'));

      final user = await repository.signUp(
        name: 'Sara',
        email: 'sara@test.com',
        password: 'secret12',
        role: UserRole.citizen,
      );

      expect(user.email, 'sara@test.com');
      expect(store.token, 'jwt-token');
      expect(store.saveCalls, 1);
    },
  );

  test('signUp maps EMAIL_EXISTS and does not save a token', () async {
    store.token = 'existing-token';
    when(
      () => remote.signUp(
        name: 'Sara',
        email: 'sara@test.com',
        password: 'secret12',
        role: UserRole.operator,
      ),
    ).thenAnswer(
      (_) async =>
          throw _httpError(409, 'EMAIL_EXISTS', path: '/api/auth/register'),
    );

    await expectLater(
      repository.signUp(
        name: 'Sara',
        email: 'sara@test.com',
        password: 'secret12',
        role: UserRole.operator,
      ),
      throwsA(isA<EmailAlreadyExistsFailure>()),
    );
    expect(store.token, 'existing-token');
    expect(store.saveCalls, 0);
  });

  test('signUp maps malformed DTO response to serialization failure and does not save', () async {
    store.token = 'existing-token';
    when(
      () => remote.signUp(
        name: 'Sara',
        email: 'sara@test.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
    ).thenAnswer(
      (_) async => AuthResponseDto(
        token: 'new-token',
        user: UserDto(
          id: 1,
          name: 'Sara',
          email: 'sara@test.com',
          role: 'dispatcher',
          createdAt: DateTime.utc(2026, 12, 18),
        ),
      ),
    );

    await expectLater(
      repository.signUp(
        name: 'Sara',
        email: 'sara@test.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
      throwsA(isA<SerializationFailure>()),
    );
    expect(store.token, 'existing-token');
    expect(store.saveCalls, 0);
  });

  test('maps an unexpected admin response for the session layer', () async {
    when(
      () => remote.signUp(
        name: 'Admin',
        email: 'admin@test.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
    ).thenAnswer((_) async => _authResponse('admin'));

    final user = await repository.signUp(
      name: 'Admin',
      email: 'admin@test.com',
      password: 'secret12',
      role: UserRole.citizen,
    );

    expect(user.role, UserRole.admin);
    expect(store.token, 'jwt-token');
    expect(store.saveCalls, 1);
  });
}

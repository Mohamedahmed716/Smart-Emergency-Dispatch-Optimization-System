import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/network/session_expiry_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

User _user(UserRole role) => User(
  id: 1,
  name: 'Test',
  email: 'test@example.com',
  role: role,
  createdAt: DateTime.utc(2026),
);

void main() {
  late MockAuthRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = MockAuthRepository();
    when(() => repository.clearLocalSession()).thenAnswer((_) async {});
    when(() => repository.signOut()).thenAnswer((_) async {});
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
  });

  ProviderSubscription<SessionState> watchSession() =>
      container.listen(sessionControllerProvider, (_, _) {});

  test('restores a stored session on startup', () async {
    final user = _user(UserRole.citizen);
    when(() => repository.restoreSession()).thenAnswer((_) async => user);

    final session = watchSession();
    await pumpEventQueue();

    expect(session.read(), isA<SessionSignedIn>());
    expect((session.read() as SessionSignedIn).user, user);
  });

  test('starts signed out when no session is stored', () async {
    when(() => repository.restoreSession()).thenAnswer((_) async => null);

    final session = watchSession();
    await pumpEventQueue();

    expect(session.read(), isA<SessionSignedOut>());
  });

  test('keeps a network failure visible for retry', () async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => throw const NoConnectionFailure());

    final session = watchSession();
    await pumpEventQueue();

    expect(session.read(), isA<SessionRestoreFailed>());
    expect(
      (session.read() as SessionRestoreFailed).failure,
      isA<NoConnectionFailure>(),
    );

    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.operator));
    await container.read(sessionControllerProvider.notifier).bootstrap();

    final signedIn = session.read() as SessionSignedIn;
    expect(signedIn.user.role, UserRole.operator);
  });

  test('sends admin accounts to the unsupported screen', () async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.admin));

    final session = watchSession();
    await pumpEventQueue();

    expect(session.read(), isA<SessionUnsupportedRole>());
  });

  test('an interceptor 401 clears the local session', () async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.citizen));

    final session = watchSession();
    await pumpEventQueue();
    container.read(sessionExpirySignalProvider.notifier).notify();
    await pumpEventQueue();

    expect(session.read(), isA<SessionSignedOut>());
    verify(() => repository.clearLocalSession()).called(1);
  });

  test('sign-out ends the session even if the server call fails', () async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.operator));
    when(() => repository.signOut())
        .thenAnswer((_) async => throw const NoConnectionFailure());

    final session = watchSession();
    await pumpEventQueue();
    await container.read(sessionControllerProvider.notifier).signOut();

    expect(session.read(), isA<SessionSignedOut>());
    verify(() => repository.signOut()).called(1);
    verifyNever(() => repository.clearLocalSession());
  });

  test('sign-out clears session when server returns 401', () async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.operator));
    when(() => repository.signOut())
        .thenAnswer((_) async => throw const UnauthorizedFailure());

    final session = watchSession();
    await pumpEventQueue();
    await container.read(sessionControllerProvider.notifier).signOut();

    expect(session.read(), isA<SessionSignedOut>());
    verifyNever(() => repository.clearLocalSession());
  });

  test('sign-out ends the session even when local clearing throws', () async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(UserRole.operator));
    when(() => repository.clearLocalSession())
        .thenAnswer((_) async => throw StateError('storage failure'));

    final session = watchSession();
    await pumpEventQueue();

    await expectLater(
      container.read(sessionControllerProvider.notifier).signOut(),
      completes,
    );
    await pumpEventQueue();

    expect(session.read(), isA<SessionSignedOut>());
  });

  test('a late restore cannot replace a newer sign-in', () async {
    final restore = Completer<User>();
    when(() => repository.restoreSession()).thenAnswer((_) => restore.future);

    final session = watchSession();
    await pumpEventQueue();

    final newerUser = _user(UserRole.operator);
    final accepted = container
        .read(sessionControllerProvider.notifier)
        .completeSignIn(newerUser);
    expect(accepted, isTrue);

    restore.complete(_user(UserRole.citizen));
    await pumpEventQueue();

    expect(session.read(), isA<SessionSignedIn>());
    expect((session.read() as SessionSignedIn).user.role, UserRole.operator);
  });

  test('a late restore cannot replace a newer sign-out', () async {
    final restore = Completer<User>();
    when(() => repository.restoreSession()).thenAnswer((_) => restore.future);

    final session = watchSession();
    await pumpEventQueue();

    await container.read(sessionControllerProvider.notifier).signOut();
    restore.complete(_user(UserRole.citizen));
    await pumpEventQueue();

    expect(session.read(), isA<SessionSignedOut>());
  });

  test('a late restore cannot replace a newer admin state', () async {
    final restore = Completer<User>();
    when(() => repository.restoreSession()).thenAnswer((_) => restore.future);

    final session = watchSession();
    await pumpEventQueue();

    final accepted = container
        .read(sessionControllerProvider.notifier)
        .completeSignIn(_user(UserRole.admin));
    expect(accepted, isFalse);

    restore.complete(_user(UserRole.citizen));
    await pumpEventQueue();

    expect(session.read(), isA<SessionUnsupportedRole>());
  });
}

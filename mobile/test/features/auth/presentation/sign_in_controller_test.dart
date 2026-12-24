import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/auth_submit_result.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/sign_in_controller.dart';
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
    when(() => repository.restoreSession()).thenAnswer((_) async => null);
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
  });

  test('starts idle', () async {
    final sub = container.listen(signInControllerProvider, (_, _) {});
    expect(sub.read(), const AsyncData<void>(null));
  });

  test('signs in and completes the session', () async {
    when(() => repository.signIn(email: 'a@b.com', password: 'secret12'))
        .thenAnswer((_) async => _user(UserRole.citizen));

    final session = container.listen(sessionControllerProvider, (_, _) {});
    await pumpEventQueue();

    final result = await container
        .read(signInControllerProvider.notifier)
        .submit(email: 'a@b.com', password: 'secret12');

    expect(result, AuthSubmitResult.signedIn);
    expect(container.read(signInControllerProvider).hasError, isFalse);
    expect(session.read(), isA<SessionSignedIn>());
  });

  test('exposes invalid credentials without signing the user out', () async {
    when(() => repository.signIn(email: 'a@b.com', password: 'wrongpass'))
        .thenAnswer((_) async => throw const InvalidCredentialsFailure());

    final session = container.listen(sessionControllerProvider, (_, _) {});
    await pumpEventQueue();

    final result = await container
        .read(signInControllerProvider.notifier)
        .submit(email: 'a@b.com', password: 'wrongpass');

    expect(result, AuthSubmitResult.failed);
    expect(
      container.read(signInControllerProvider).error,
      isA<InvalidCredentialsFailure>(),
    );
    expect(session.read(), isA<SessionSignedOut>());
  });

  test('reports an unsupported role as a non-success', () async {
    when(() => repository.signIn(email: 'admin@b.com', password: 'secret12'))
        .thenAnswer((_) async => _user(UserRole.admin));

    final session = container.listen(sessionControllerProvider, (_, _) {});
    await pumpEventQueue();

    final result = await container
        .read(signInControllerProvider.notifier)
        .submit(email: 'admin@b.com', password: 'secret12');

    expect(result, AuthSubmitResult.unsupportedRole);
    expect(container.read(signInControllerProvider).hasError, isFalse);
    expect(session.read(), isA<SessionUnsupportedRole>());
  });

  test('ignores duplicate submits while loading', () async {
    when(() => repository.signIn(email: 'a@b.com', password: 'secret12'))
        .thenAnswer((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return _user(UserRole.citizen);
        });

    final subscription = container.listen(signInControllerProvider, (_, _) {});
    addTearDown(subscription.close);
    final notifier = container.read(signInControllerProvider.notifier);
    final first = notifier.submit(email: 'a@b.com', password: 'secret12');
    final second = notifier.submit(email: 'a@b.com', password: 'secret12');
    final results = await Future.wait([first, second]);

    expect(results[0], AuthSubmitResult.signedIn);
    expect(results[1], AuthSubmitResult.failed);
    verify(() => repository.signIn(email: 'a@b.com', password: 'secret12'))
        .called(1);
  });
}

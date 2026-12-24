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
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/sign_up_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

User _user(UserRole role) => User(
  id: 2,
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

  setUpAll(() {
    registerFallbackValue(UserRole.citizen);
  });

  test('signs up and completes the session', () async {
    when(
      () => repository.signUp(
        name: 'Test',
        email: 'a@b.com',
        password: 'secret12',
        role: UserRole.operator,
      ),
    ).thenAnswer((_) async => _user(UserRole.operator));

    final session = container.listen(sessionControllerProvider, (_, _) {});
    await pumpEventQueue();

    final result = await container
        .read(signUpControllerProvider.notifier)
        .submit(
          name: 'Test',
          email: 'a@b.com',
          password: 'secret12',
          role: UserRole.operator,
        );

    expect(result, AuthSubmitResult.signedIn);
    expect(container.read(signUpControllerProvider).hasError, isFalse);
    expect(session.read(), isA<SessionSignedIn>());
  });

  test('exposes email exists failure without signing the user in', () async {
    when(
      () => repository.signUp(
        name: 'Test',
        email: 'a@b.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
    ).thenAnswer((_) async => throw const EmailAlreadyExistsFailure());

    final session = container.listen(sessionControllerProvider, (_, _) {});
    await pumpEventQueue();

    final result = await container
        .read(signUpControllerProvider.notifier)
        .submit(
          name: 'Test',
          email: 'a@b.com',
          password: 'secret12',
          role: UserRole.citizen,
        );

    expect(result, AuthSubmitResult.failed);
    expect(
      container.read(signUpControllerProvider).error,
      isA<EmailAlreadyExistsFailure>(),
    );
    expect(session.read(), isA<SessionSignedOut>());
  });

  test('reports an unexpected admin response as a non-success', () async {
    when(
      () => repository.signUp(
        name: 'Admin',
        email: 'admin@b.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
    ).thenAnswer((_) async => _user(UserRole.admin));

    final session = container.listen(sessionControllerProvider, (_, _) {});
    await pumpEventQueue();

    final result = await container
        .read(signUpControllerProvider.notifier)
        .submit(
          name: 'Admin',
          email: 'admin@b.com',
          password: 'secret12',
          role: UserRole.citizen,
        );

    expect(result, AuthSubmitResult.unsupportedRole);
    expect(session.read(), isA<SessionUnsupportedRole>());
  });

  test('ignores duplicate submits while loading', () async {
    when(
      () => repository.signUp(
        name: 'Test',
        email: 'a@b.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
    ).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return _user(UserRole.citizen);
    });

    final subscription = container.listen(signUpControllerProvider, (_, _) {});
    addTearDown(subscription.close);
    final notifier = container.read(signUpControllerProvider.notifier);
    final first = notifier.submit(
      name: 'Test',
      email: 'a@b.com',
      password: 'secret12',
      role: UserRole.citizen,
    );
    final second = notifier.submit(
      name: 'Test',
      email: 'a@b.com',
      password: 'secret12',
      role: UserRole.citizen,
    );
    final results = await Future.wait([first, second]);

    expect(results[0], AuthSubmitResult.signedIn);
    expect(results[1], AuthSubmitResult.failed);
    verify(
      () => repository.signUp(
        name: 'Test',
        email: 'a@b.com',
        password: 'secret12',
        role: UserRole.citizen,
      ),
    ).called(1);
  });
}

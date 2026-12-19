import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

User _user(int id, UserRole role) => User(
  id: id,
  name: 'User $id',
  email: 'user$id@example.com',
  role: role,
  createdAt: DateTime.utc(2026),
);

void main() {
  test('per-user provider resets when the signed-in user changes', () async {
    final repository = MockAuthRepository();
    when(() => repository.clearLocalSession()).thenAnswer((_) async {});
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(1, UserRole.citizen));

    var builds = 0;
    final perUser = Provider<int>((ref) {
      ref.watch(currentUserIdProvider);
      return ++builds;
    });

    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    container.listen(sessionControllerProvider, (_, _) {});
    container.listen(perUser, (_, _) {});

    await pumpEventQueue();
    expect(container.read(currentUserProvider)?.id, 1);
    final buildsAfterRestore = container.read(perUser);

    // A different user signs in -> id changes -> provider rebuilds/resets.
    when(() => repository.restoreSession())
        .thenAnswer((_) async => _user(2, UserRole.citizen));
    await container.read(sessionControllerProvider.notifier).bootstrap();
    await pumpEventQueue();

    expect(container.read(currentUserProvider)?.id, 2);
    expect(container.read(perUser), buildsAfterRestore + 1);
  });

  test(
    'per-user provider does not reset when the same user is restored',
    () async {
      final repository = MockAuthRepository();
      when(() => repository.clearLocalSession()).thenAnswer((_) async {});
      when(() => repository.restoreSession())
          .thenAnswer((_) async => _user(1, UserRole.operator));

      var builds = 0;
      final perUser = Provider<int>((ref) {
        ref.watch(currentUserIdProvider);
        return ++builds;
      });

      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      container.listen(sessionControllerProvider, (_, _) {});
      container.listen(perUser, (_, _) {});

      await pumpEventQueue();
      final buildsAfterRestore = container.read(perUser);

      await container.read(sessionControllerProvider.notifier).bootstrap();
      await pumpEventQueue();

      expect(container.read(currentUserProvider)?.id, 1);
      expect(container.read(perUser), buildsAfterRestore);
    },
  );
}

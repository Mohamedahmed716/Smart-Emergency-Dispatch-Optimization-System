import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_dispatch_mobile/app/realtime_connection.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';

import 'fake_realtime_client.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class FakeTokenStore implements TokenStore {
  String? value;
  @override
  Future<void> clear() async => value = null;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> save(String token) async => value = token;
}

User _user(int id) => User(
  id: id,
  name: 'User $id',
  email: 'u$id@example.com',
  role: UserRole.citizen,
  createdAt: DateTime.utc(2026),
);

Future<void> _waitForSignedIn(ProviderContainer container) async {
  for (var i = 0; i < 10; i++) {
    await pumpEventQueue();
    if (container.read(sessionControllerProvider) is SessionSignedIn) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('connects when signed in and disconnects on sign-out', () async {
    final repository = MockAuthRepository();
    final tokenStore = FakeTokenStore()..value = 'jwt';
    final fakeClient = FakeRealtimeClient();

    when(() => repository.restoreSession()).thenAnswer((_) async => _user(1));
    when(() => repository.clearLocalSession()).thenAnswer((_) async {
      tokenStore.value = null;
    });
    when(() => repository.signOut()).thenAnswer((_) async {});

    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        tokenStoreProvider.overrideWithValue(tokenStore),
        realtimeClientProvider.overrideWithValue(fakeClient),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(fakeClient.dispose);

    container.listen(sessionControllerProvider, (_, _) {});
    container.listen(realtimeConnectionControllerProvider, (_, _) {});

    await _waitForSignedIn(container);
    await pumpEventQueue();

    expect(fakeClient.connectCalls, 1);
    expect(fakeClient.lastToken, 'jwt');

    await container.read(sessionControllerProvider.notifier).signOut();
    await pumpEventQueue();

    expect(fakeClient.disconnectCalls, greaterThanOrEqualTo(1));
  });

  test('emits reconnect signal when the client reconnects', () async {
    final repository = MockAuthRepository();
    final tokenStore = FakeTokenStore()..value = 'jwt';
    final fakeClient = FakeRealtimeClient();
    when(() => repository.restoreSession()).thenAnswer((_) async => _user(1));
    when(() => repository.clearLocalSession()).thenAnswer((_) async {});

    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        tokenStoreProvider.overrideWithValue(tokenStore),
        realtimeClientProvider.overrideWithValue(fakeClient),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(fakeClient.dispose);

    container.listen(sessionControllerProvider, (_, _) {});
    container.listen(realtimeConnectionControllerProvider, (_, _) {});

    await _waitForSignedIn(container);
    await pumpEventQueue();

    final before = container.read(realtimeReconnectSignalProvider);
    fakeClient.emitReconnect();
    await pumpEventQueue();

    expect(container.read(realtimeReconnectSignalProvider), before + 1);
  });

  test('emits reconnect signal on app resume while signed in', () async {
    final repository = MockAuthRepository();
    final tokenStore = FakeTokenStore()..value = 'jwt';
    final fakeClient = FakeRealtimeClient();
    when(() => repository.restoreSession()).thenAnswer((_) async => _user(1));
    when(() => repository.clearLocalSession()).thenAnswer((_) async {});

    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        tokenStoreProvider.overrideWithValue(tokenStore),
        realtimeClientProvider.overrideWithValue(fakeClient),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(fakeClient.dispose);

    container.listen(sessionControllerProvider, (_, _) {});
    container.listen(realtimeConnectionControllerProvider, (_, _) {});

    await _waitForSignedIn(container);
    await pumpEventQueue();

    final before = container.read(realtimeReconnectSignalProvider);
    final binding = TestWidgetsFlutterBinding.instance;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpEventQueue();
    await pumpEventQueue();

    expect(
      container.read(realtimeReconnectSignalProvider),
      greaterThan(before),
    );
    expect(fakeClient.connectCalls, greaterThanOrEqualTo(2));
  });
}

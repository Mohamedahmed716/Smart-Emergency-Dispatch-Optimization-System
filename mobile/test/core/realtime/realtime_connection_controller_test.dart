import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_controller.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_session_signal.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';

import 'fake_realtime_client.dart';

class FakeTokenStore implements TokenStore {
  String? value;
  @override
  Future<void> clear() async => value = null;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> save(String token) async => value = token;
}

class FlakyTokenStore implements TokenStore {
  String? value = 'jwt';
  int failuresRemaining = 1;

  @override
  Future<void> clear() async => value = null;
  @override
  Future<String?> read() async {
    if (failuresRemaining > 0) {
      failuresRemaining--;
      throw StateError('secure storage unavailable');
    }
    return value;
  }

  @override
  Future<void> save(String token) async => value = token;
}

class GatedTokenStore implements TokenStore {
  GatedTokenStore(this.value);

  String? value;
  final gate = Completer<void>();

  @override
  Future<void> clear() async => value = null;
  @override
  Future<String?> read() => gate.future.then((_) => value);
  @override
  Future<void> save(String token) async => value = token;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer makeContainer(
    TokenStore tokenStore,
    FakeRealtimeClient fakeClient,
  ) {
    final container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        tokenStoreProvider.overrideWithValue(tokenStore),
        realtimeClientProvider.overrideWithValue(fakeClient),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(fakeClient.dispose);
    container.listen(realtimeConnectionControllerProvider, (_, _) {});
    return container;
  }

  void signIn(ProviderContainer container, int userId) {
    container.read(realtimeSessionSignalProvider.notifier).setUserId(userId);
  }

  void signOut(ProviderContainer container) {
    container.read(realtimeSessionSignalProvider.notifier).setUserId(null);
  }

  test(
    'connects when a user is signalled and disconnects when cleared',
    () async {
      final tokenStore = FakeTokenStore()..value = 'jwt';
      final fakeClient = FakeRealtimeClient();
      final container = makeContainer(tokenStore, fakeClient);
      await pumpEventQueue();

      signIn(container, 1);
      await pumpEventQueue();

      expect(fakeClient.connectCalls, 1);
      expect(fakeClient.lastToken, 'jwt');

      signOut(container);
      await pumpEventQueue();

      expect(fakeClient.disconnectCalls, greaterThanOrEqualTo(1));
    },
  );

  test('emits reconnect signal when the client reconnects', () async {
    final tokenStore = FakeTokenStore()..value = 'jwt';
    final fakeClient = FakeRealtimeClient();
    final container = makeContainer(tokenStore, fakeClient);

    signIn(container, 1);
    await pumpEventQueue();

    final before = container.read(realtimeReconnectSignalProvider);
    fakeClient.emitReconnect();
    await pumpEventQueue();

    expect(container.read(realtimeReconnectSignalProvider), before + 1);
  });

  test('emits reconnect signal on app resume while signed in', () async {
    final tokenStore = FakeTokenStore()..value = 'jwt';
    final fakeClient = FakeRealtimeClient();
    final container = makeContainer(tokenStore, fakeClient);

    signIn(container, 1);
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

  test('does not connect after sign-out during a pending token read', () async {
    final tokenStore = GatedTokenStore('jwt');
    final fakeClient = FakeRealtimeClient();
    final container = makeContainer(tokenStore, fakeClient);

    signIn(container, 1);
    await pumpEventQueue();
    expect(fakeClient.connectCalls, 0);

    signOut(container);
    await pumpEventQueue();
    expect(fakeClient.disconnectCalls, greaterThanOrEqualTo(1));

    tokenStore.gate.complete();
    await pumpEventQueue();
    await pumpEventQueue();
    expect(fakeClient.connectCalls, 0);

    signIn(container, 1);
    await pumpEventQueue();
    expect(fakeClient.connectCalls, 1);
    expect(fakeClient.lastToken, 'jwt');
  });

  test(
    'token read failure lands in disconnected and retries on resume',
    () async {
      final tokenStore = FlakyTokenStore();
      final fakeClient = FakeRealtimeClient();
      final container = makeContainer(tokenStore, fakeClient);

      signIn(container, 1);
      await pumpEventQueue();
      await pumpEventQueue();

      expect(
        container.read(realtimeConnectionControllerProvider),
        RealtimeConnectionStatus.disconnected,
      );
      expect(fakeClient.connectCalls, 0);

      final binding = TestWidgetsFlutterBinding.instance;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();
      await pumpEventQueue();

      expect(fakeClient.connectCalls, 1);
      expect(fakeClient.lastToken, 'jwt');
      expect(
        container.read(realtimeConnectionControllerProvider),
        RealtimeConnectionStatus.connected,
      );
    },
  );
}

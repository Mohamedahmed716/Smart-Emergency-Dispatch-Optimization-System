import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client_provider.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_session_signal.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';

part 'generated/realtime_connection_controller.g.dart';

/// Owns the realtime connection.
///
/// Connects when [RealtimeSessionSignalProvider] carries a user id and
/// disconnects when it clears (sign-out/expiry, notified by the session
/// controller). After reconnect and after app resume, emits
/// [realtimeReconnectSignalProvider] so features refetch (events are
/// not replayed).
@Riverpod(keepAlive: true)
class RealtimeConnectionController extends _$RealtimeConnectionController {
  StreamSubscription<RealtimeConnectionStatus>? _statusSub;
  StreamSubscription<void>? _reconnectedSub;
  AppLifecycleListener? _lifecycle;
  int _generation = 0;

  @override
  RealtimeConnectionStatus build() {
    final generation = ++_generation;
    final client = ref.watch(realtimeClientProvider);
    final userId = ref.watch(realtimeSessionSignalProvider);

    _statusSub ??= client.status.listen((status) {
      state = status;
    });
    _reconnectedSub ??= client.reconnected.listen((_) {
      ref.read(realtimeReconnectSignalProvider.notifier).notify();
    });
    _lifecycle ??= AppLifecycleListener(onResume: _onResume);

    ref.onDispose(() {
      unawaited(_statusSub?.cancel());
      unawaited(_reconnectedSub?.cancel());
      _statusSub = null;
      _reconnectedSub = null;
      _lifecycle?.dispose();
      _lifecycle = null;
    });

    if (userId == null) {
      unawaited(client.disconnect());
      return RealtimeConnectionStatus.disconnected;
    }
    unawaited(_connect(generation));
    return RealtimeConnectionStatus.connecting;
  }

  void _onResume() {
    final userId = ref.read(realtimeSessionSignalProvider);
    if (userId == null) return;
    // Events are not replayed after resume: tell features to refetch.
    ref.read(realtimeReconnectSignalProvider.notifier).notify();
    unawaited(_connect(_generation));
  }

  Future<void> _connect(int generation) async {
    final userId = ref.read(realtimeSessionSignalProvider);
    if (userId == null) return;
    final String? token;
    try {
      token = await ref.read(tokenStoreProvider).read();
    } catch (_) {
      // Secure storage can fail (platform exception). Land in a safe,
      // visible state instead of leaking an unhandled async error and
      // staying in `connecting`; the next app resume retries.
      _failToDisconnected(generation, userId);
      return;
    }
    // Sign-out/expiry (or a user switch) while the token read was pending
    // rebuilds this provider and bumps the generation: never connect
    // with the stale token afterwards.
    if (!ref.mounted || generation != _generation) return;
    if (ref.read(realtimeSessionSignalProvider) != userId) return;
    if (token == null || token.isEmpty) {
      _failToDisconnected(generation, userId);
      return;
    }
    try {
      await ref.read(realtimeClientProvider).connect(token: token);
    } catch (_) {
      _failToDisconnected(generation, userId);
    }
  }

  void _failToDisconnected(int generation, int userId) {
    if (!ref.mounted || generation != _generation) return;
    if (ref.read(realtimeSessionSignalProvider) != userId) return;
    state = RealtimeConnectionStatus.disconnected;
  }
}

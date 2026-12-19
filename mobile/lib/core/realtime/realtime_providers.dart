import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/config/app_config.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_reconnect_signal.dart';
import 'package:smart_dispatch_mobile/core/realtime/stomp_realtime_client.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';

part 'generated/realtime_providers.g.dart';

@Riverpod(keepAlive: true)
RealtimeClient realtimeClient(Ref ref) {
  final baseUrl = ref.watch(appConfigProvider).normalizedApiBaseUrl;
  final wsUrl = _toWebSocketUrl('$baseUrl/ws');
  final client = StompRealtimeClient(url: wsUrl);
  ref.onDispose(client.dispose);
  return client;
}

String _toWebSocketUrl(String httpUrl) {
  if (httpUrl.startsWith('https://')) {
    return 'wss://${httpUrl.substring('https://'.length)}';
  }
  if (httpUrl.startsWith('http://')) {
    return 'ws://${httpUrl.substring('http://'.length)}';
  }
  return httpUrl;
}

/// Owns the realtime connection.
///
/// Connects when a user is signed in and disconnects on sign-out/expiry.
/// After reconnect and after app resume, emits [realtimeReconnectSignalProvider]
/// so features refetch (events are not replayed).
@Riverpod(keepAlive: true)
class RealtimeConnectionController extends _$RealtimeConnectionController {
  StreamSubscription<RealtimeConnectionStatus>? _statusSub;
  StreamSubscription<void>? _reconnectedSub;
  AppLifecycleListener? _lifecycle;

  @override
  RealtimeConnectionStatus build() {
    final client = ref.watch(realtimeClientProvider);
    final userId = ref.watch(currentUserIdProvider);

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
    unawaited(_connect());
    return RealtimeConnectionStatus.connecting;
  }

  void _onResume() {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    // Events are not replayed after resume: tell features to refetch.
    ref.read(realtimeReconnectSignalProvider.notifier).notify();
    unawaited(_connect());
  }

  Future<void> _connect() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final token = await ref.read(tokenStoreProvider).read();
    if (token == null || token.isEmpty) return;
    await ref.read(realtimeClientProvider).connect(token: token);
  }
}

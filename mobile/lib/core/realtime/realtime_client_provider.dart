import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/config/app_config.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/stomp_realtime_client.dart';

part 'generated/realtime_client_provider.g.dart';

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

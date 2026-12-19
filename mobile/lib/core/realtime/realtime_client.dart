import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';

/// Abstraction over the realtime transport (STOMP in production).
abstract interface class RealtimeClient {
  Stream<RealtimeConnectionStatus> get status;

  /// Emits after a successful reconnect (not the initial connect).
  Stream<void> get reconnected;

  Future<void> connect({required String token});

  Future<void> disconnect();

  /// Subscribes to [destination] and returns decoded events.
  Stream<RealtimeEvent> subscribe(String destination);

  void send({
    required String destination,
    String? body,
    Map<String, String>? headers,
  });
}

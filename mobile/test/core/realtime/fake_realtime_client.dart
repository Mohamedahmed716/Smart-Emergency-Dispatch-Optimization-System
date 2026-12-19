import 'dart:async';

import 'package:smart_dispatch_mobile/core/realtime/realtime_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';

class FakeRealtimeClient implements RealtimeClient {
  final _statusController =
      StreamController<RealtimeConnectionStatus>.broadcast();
  final _reconnectedController = StreamController<void>.broadcast();

  String? lastToken;
  int connectCalls = 0;
  int disconnectCalls = 0;
  final List<String> subscribedDestinations = [];

  @override
  Stream<RealtimeConnectionStatus> get status => _statusController.stream;

  @override
  Stream<void> get reconnected => _reconnectedController.stream;

  @override
  Future<void> connect({required String token}) async {
    connectCalls++;
    lastToken = token;
    _statusController.add(RealtimeConnectionStatus.connected);
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    _statusController.add(RealtimeConnectionStatus.disconnected);
  }

  @override
  Stream<RealtimeEvent> subscribe(String destination) {
    subscribedDestinations.add(destination);
    return const Stream<RealtimeEvent>.empty();
  }

  @override
  void send({
    required String destination,
    String? body,
    Map<String, String>? headers,
  }) {}

  void emitStatus(RealtimeConnectionStatus value) =>
      _statusController.add(value);

  void emitReconnect() => _reconnectedController.add(null);

  Future<void> dispose() async {
    await _statusController.close();
    await _reconnectedController.close();
  }
}

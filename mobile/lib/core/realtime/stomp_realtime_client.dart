import 'dart:async';
import 'dart:convert';

import 'package:smart_dispatch_mobile/core/realtime/realtime_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

/// STOMP implementation of [RealtimeClient].
///
/// Sends the auth token in CONNECT headers (never the URL). Reconnects with
/// capped exponential backoff when the connection drops unexpectedly.
final class StompRealtimeClient implements RealtimeClient {
  StompRealtimeClient({
    required this.url,
    this.initialDelay = const Duration(seconds: 1),
    this.maxDelay = const Duration(seconds: 30),
  });

  final String url;
  final Duration initialDelay;
  final Duration maxDelay;

  final _statusController =
      StreamController<RealtimeConnectionStatus>.broadcast();
  final _reconnectedController = StreamController<void>.broadcast();

  StompClient? _client;
  String? _token;
  bool _intentionalDisconnect = false;
  bool _hasConnectedBefore = false;
  bool _reconnectScheduled = false;
  Duration _nextDelay = Duration.zero;
  Timer? _reconnectTimer;

  @override
  Stream<RealtimeConnectionStatus> get status => _statusController.stream;

  @override
  Stream<void> get reconnected => _reconnectedController.stream;

  @override
  Future<void> connect({required String token}) async {
    _token = token;
    _intentionalDisconnect = false;
    _reconnectTimer?.cancel();
    _reconnectScheduled = false;
    _nextDelay = initialDelay;
    _activate();
  }

  void _activate() {
    if (_intentionalDisconnect || _token == null) return;
    _statusController.add(RealtimeConnectionStatus.connecting);
    final token = _token!;
    _client = StompClient(
      config: StompConfig(
        url: url,
        // Auto-reconnect disabled; we handle capped exponential backoff ourselves.
        reconnectDelay: Duration.zero,
        stompConnectHeaders: {'Authorization': 'Bearer $token'},
        onConnect: _onConnect,
        onStompError: (_) => _handleUnexpectedDisconnect(),
        onWebSocketError: (_) => _handleUnexpectedDisconnect(),
        onWebSocketDone: _handleUnexpectedDisconnect,
        onDisconnect: (_) {
          if (!_intentionalDisconnect) _handleUnexpectedDisconnect();
        },
      ),
    );
    _client!.activate();
  }

  void _onConnect(StompFrame frame) {
    _reconnectTimer?.cancel();
    _reconnectScheduled = false;
    _nextDelay = initialDelay;
    _statusController.add(RealtimeConnectionStatus.connected);
    if (_hasConnectedBefore) {
      _reconnectedController.add(null);
    }
    _hasConnectedBefore = true;
  }

  void _handleUnexpectedDisconnect() {
    if (_intentionalDisconnect || _reconnectScheduled) return;
    _reconnectScheduled = true;
    _client?.deactivate();
    _client = null;
    _statusController.add(RealtimeConnectionStatus.disconnected);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(_nextDelay, () {
      _reconnectScheduled = false;
      _nextDelay = _nextDelay * 2;
      if (_nextDelay > maxDelay) _nextDelay = maxDelay;
      _activate();
    });
  }

  @override
  Future<void> disconnect() async {
    _intentionalDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectScheduled = false;
    _token = null;
    final client = _client;
    _client = null;
    client?.deactivate();
    _statusController.add(RealtimeConnectionStatus.disconnected);
  }

  @override
  Stream<RealtimeEvent> subscribe(String destination) {
    late StreamController<RealtimeEvent> controller;
    void Function({Map<String, String>? unsubscribeHeaders})? unsubscribe;

    controller = StreamController<RealtimeEvent>(
      onListen: () {
        final client = _client;
        if (client == null || !client.connected) return;
        unsubscribe = client.subscribe(
          destination: destination,
          callback: (frame) {
            final event = _parseEvent(frame.body);
            if (event != null) controller.add(event);
          },
        );
      },
      onCancel: () {
        final fn = unsubscribe;
        unsubscribe = null;
        fn?.call();
      },
    );

    return controller.stream;
  }

  RealtimeEvent? _parseEvent(String? body) {
    if (body == null || body.isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) return null;
      final name =
          (decoded['name'] ?? decoded['type'] ?? decoded['event']) as String? ??
          'message';
      final timestampRaw = decoded['timestamp'] ?? decoded['occurredAt'];
      final timestamp = timestampRaw is String
          ? DateTime.tryParse(timestampRaw)?.toLocal() ?? DateTime.now()
          : DateTime.now();
      final data = switch (decoded['data'] ?? decoded['payload']) {
        final Map<String, Object?> map => map,
        _ => decoded,
      };
      return RealtimeEvent(name: name, timestamp: timestamp, data: data);
    } on FormatException {
      return null;
    }
  }

  @override
  void send({
    required String destination,
    String? body,
    Map<String, String>? headers,
  }) {
    final client = _client;
    if (client == null || !client.connected) return;
    client.send(destination: destination, body: body, headers: headers);
  }

  void dispose() {
    _reconnectTimer?.cancel();
    unawaited(_statusController.close());
    unawaited(_reconnectedController.close());
  }
}

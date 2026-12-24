import 'dart:async';
import 'dart:convert';

import 'package:smart_dispatch_mobile/core/realtime/realtime_client.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_event.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

typedef StompClientFactory = StompClient Function(StompConfig config);

/// STOMP implementation of [RealtimeClient].
///
/// Sends the auth token in CONNECT headers (never the URL). Reconnects with
/// capped exponential backoff when the connection drops unexpectedly.
final class StompRealtimeClient implements RealtimeClient {
  StompRealtimeClient({
    required this.url,
    this.initialDelay = const Duration(seconds: 1),
    this.maxDelay = const Duration(seconds: 30),
    StompClientFactory? clientFactory,
  }) : _clientFactory = clientFactory ?? _defaultFactory;

  static StompClient _defaultFactory(StompConfig config) =>
      StompClient(config: config);

  final String url;
  final Duration initialDelay;
  final Duration maxDelay;
  final StompClientFactory _clientFactory;

  final _statusController =
      StreamController<RealtimeConnectionStatus>.broadcast();
  final _reconnectedController = StreamController<void>.broadcast();
  final Map<int, _SubscriptionRecord> _subscriptions = {};

  StompClient? _client;
  String? _token;
  bool _intentionalDisconnect = false;
  bool _hasConnectedBefore = false;
  bool _reconnectScheduled = false;
  Duration _nextDelay = Duration.zero;
  Timer? _reconnectTimer;
  int _nextSubscriptionId = 0;

  @override
  Stream<RealtimeConnectionStatus> get status => _statusController.stream;

  @override
  Stream<void> get reconnected => _reconnectedController.stream;

  @override
  Future<void> connect({required String token}) async {
    if (_intentionalDisconnect == false &&
        _token == token &&
        _client != null &&
        (_client!.connected || _client!.isActive)) {
      return;
    }
    _token = token;
    _intentionalDisconnect = false;
    _reconnectTimer?.cancel();
    _reconnectScheduled = false;
    _nextDelay = initialDelay;
    _activate();
  }

  void _activate() {
    if (_intentionalDisconnect || _token == null) return;
    final previous = _client;
    _client = null;
    previous?.deactivate();
    _statusController.add(RealtimeConnectionStatus.connecting);
    final token = _token!;
    late final StompClient client;
    client = _clientFactory(
      StompConfig(
        url: url,
        // Auto-reconnect disabled; we handle capped exponential backoff ourselves.
        reconnectDelay: Duration.zero,
        stompConnectHeaders: {'Authorization': 'Bearer $token'},
        onConnect: (frame) {
          if (identical(_client, client)) _onConnect(frame);
        },
        onStompError: (_) {
          if (identical(_client, client)) _handleUnexpectedDisconnect();
        },
        onWebSocketError: (_) {
          if (identical(_client, client)) _handleUnexpectedDisconnect();
        },
        onWebSocketDone: () {
          if (identical(_client, client)) _handleUnexpectedDisconnect();
        },
        onDisconnect: (_) {
          if (!_intentionalDisconnect && identical(_client, client)) {
            _handleUnexpectedDisconnect();
          }
        },
      ),
    );
    _client = client;
    client.activate();
  }

  void _onConnect(StompFrame frame) {
    _reconnectTimer?.cancel();
    _reconnectScheduled = false;
    _nextDelay = initialDelay;
    _statusController.add(RealtimeConnectionStatus.connected);
    _attachAllSubscriptions();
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
    _clearAttachedSubscriptions();
    _statusController.add(RealtimeConnectionStatus.disconnected);
    _reconnectTimer?.cancel();
    final delay = _nextDelay;
    _reconnectTimer = Timer(delay, () {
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
    _clearAttachedSubscriptions();
    client?.deactivate();
    _statusController.add(RealtimeConnectionStatus.disconnected);
  }

  @override
  Stream<RealtimeEvent> subscribe(String destination) {
    late StreamController<RealtimeEvent> controller;
    late int id;
    controller = StreamController<RealtimeEvent>(
      onListen: () {
        id = _nextSubscriptionId++;
        _subscriptions[id] = _SubscriptionRecord(
          destination: destination,
          controller: controller,
        );
        _attachSubscription(id);
      },
      onCancel: () {
        final record = _subscriptions.remove(id);
        record?.unsubscribe?.call();
      },
    );

    return controller.stream;
  }

  void _attachSubscription(int id) {
    final record = _subscriptions[id];
    final client = _client;
    if (record == null || client == null || !client.connected) return;
    record.unsubscribe?.call();
    record.unsubscribe = client.subscribe(
      destination: record.destination,
      callback: (frame) {
        final event = _parseEvent(frame.body);
        if (event != null && !record.controller.isClosed) {
          record.controller.add(event);
        }
      },
    );
  }

  void _attachAllSubscriptions() {
    for (final id in _subscriptions.keys.toList()) {
      _attachSubscription(id);
    }
  }

  void _clearAttachedSubscriptions() {
    for (final record in _subscriptions.values) {
      record.unsubscribe = null;
    }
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
    _intentionalDisconnect = true;
    _reconnectTimer?.cancel();
    final client = _client;
    _client = null;
    client?.deactivate();
    unawaited(_statusController.close());
    unawaited(_reconnectedController.close());
  }
}

class _SubscriptionRecord {
  _SubscriptionRecord({required this.destination, required this.controller});

  final String destination;
  final StreamController<RealtimeEvent> controller;
  void Function({Map<String, String>? unsubscribeHeaders})? unsubscribe;
}

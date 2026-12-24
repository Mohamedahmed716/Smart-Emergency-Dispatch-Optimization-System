import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_connection_status.dart';
import 'package:smart_dispatch_mobile/core/realtime/stomp_realtime_client.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

class FakeStompClient implements StompClient {
  FakeStompClient(this._config);

  final StompConfig _config;
  int activateCount = 0;
  int deactivateCount = 0;
  bool _connected = false;
  bool _isActive = false;
  final List<FakeSubscription> subscriptions = [];

  @override
  StompConfig get config => _config;

  @override
  bool get connected => _connected;

  @override
  bool get isActive => _isActive;

  @override
  void activate() {
    activateCount++;
    _isActive = true;
  }

  @override
  void deactivate() {
    deactivateCount++;
    _isActive = false;
    _connected = false;
  }

  @override
  StompUnsubscribe subscribe({
    required String destination,
    required StompFrameCallback callback,
    Map<String, String>? headers,
  }) {
    final sub = FakeSubscription(destination: destination, callback: callback);
    subscriptions.add(sub);
    return ({Map<String, String>? unsubscribeHeaders}) {
      sub.unsubscribed = true;
    };
  }

  @override
  void send({
    required String destination,
    Map<String, String>? headers,
    String? body,
    Uint8List? binaryBody,
  }) {}

  @override
  void ack({required String id, Map<String, String>? headers}) {}

  @override
  void nack({required String id, Map<String, String>? headers}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  void triggerConnect() {
    _connected = true;
    _isActive = true;
    _config.onConnect(StompFrame(command: 'CONNECTED', headers: const {}));
  }

  void triggerWebSocketDone() {
    _connected = false;
    _isActive = false;
    _config.onWebSocketDone();
  }
}

class FakeSubscription {
  FakeSubscription({required this.destination, required this.callback});
  final String destination;
  final StompFrameCallback callback;
  bool unsubscribed = false;
}

void main() {
  test('sends token in STOMP CONNECT headers and not URL', () async {
    final clients = <FakeStompClient>[];
    final client = StompRealtimeClient(
      url: 'ws://localhost:8080/ws',
      clientFactory: (config) {
        final fake = FakeStompClient(config);
        clients.add(fake);
        return fake;
      },
    );
    addTearDown(client.dispose);

    await client.connect(token: 'secret');

    expect(clients, hasLength(1));
    final config = clients.single.config;
    expect(config.url, 'ws://localhost:8080/ws');
    expect(config.stompConnectHeaders, {'Authorization': 'Bearer secret'});
    expect(config.webSocketConnectHeaders, isNull);
    expect(config.reconnectDelay, Duration.zero);
  });

  test('emits reconnected after a non-initial connect', () async {
    final clients = <FakeStompClient>[];
    final client = StompRealtimeClient(
      url: 'ws://localhost:8080/ws',
      initialDelay: Duration.zero,
      maxDelay: Duration.zero,
      clientFactory: (config) {
        final fake = FakeStompClient(config);
        clients.add(fake);
        return fake;
      },
    );
    addTearDown(client.dispose);

    final reconnects = <void>[];
    client.reconnected.listen(reconnects.add);

    await client.connect(token: 'secret');
    clients.single.triggerConnect();
    await pumpEventQueue();
    expect(reconnects, isEmpty);

    clients.single.triggerWebSocketDone();
    await pumpEventQueue();
    await pumpEventQueue();

    expect(clients, hasLength(2));
    clients.last.triggerConnect();
    await pumpEventQueue();
    expect(reconnects, hasLength(1));
  });

  test('reattaches existing subscriptions on reconnect', () async {
    final clients = <FakeStompClient>[];
    final client = StompRealtimeClient(
      url: 'ws://localhost:8080/ws',
      initialDelay: Duration.zero,
      maxDelay: Duration.zero,
      clientFactory: (config) {
        final fake = FakeStompClient(config);
        clients.add(fake);
        return fake;
      },
    );
    addTearDown(client.dispose);

    final events = <String>[];
    client.subscribe('/topic/operator.1').listen((e) => events.add(e.name));

    await client.connect(token: 'secret');
    clients[0].triggerConnect();
    await pumpEventQueue();

    expect(clients[0].subscriptions, hasLength(1));
    clients[0].subscriptions.single.callback(
      StompFrame(
        command: 'MESSAGE',
        headers: const {},
        body: '{"name":"assignment:created","timestamp":"2026-01-01T00:00:00Z","data":{}}',
      ),
    );
    await pumpEventQueue();
    expect(events, ['assignment:created']);

    clients[0].triggerWebSocketDone();
    await pumpEventQueue();
    await pumpEventQueue();

    expect(clients, hasLength(2));
    clients[1].triggerConnect();
    await pumpEventQueue();
    expect(clients[1].subscriptions, hasLength(1));

    clients[1].subscriptions.single.callback(
      StompFrame(
        command: 'MESSAGE',
        headers: const {},
        body: '{"name":"assignment:created","timestamp":"2026-01-01T00:00:00Z","data":{"id":2}}',
      ),
    );
    await pumpEventQueue();
    expect(events, ['assignment:created', 'assignment:created']);
  });

  test('does not reconnect after intentional disconnect', () async {
    final clients = <FakeStompClient>[];
    final client = StompRealtimeClient(
      url: 'ws://localhost:8080/ws',
      initialDelay: Duration.zero,
      maxDelay: Duration.zero,
      clientFactory: (config) {
        final fake = FakeStompClient(config);
        clients.add(fake);
        return fake;
      },
    );
    addTearDown(client.dispose);

    final statuses = <RealtimeConnectionStatus>[];
    client.status.listen(statuses.add);

    await client.connect(token: 'secret');
    clients.single.triggerConnect();
    await client.disconnect();
    await pumpEventQueue();
    await pumpEventQueue();

    expect(clients, hasLength(1));
    expect(clients.single.deactivateCount, 1);
    expect(statuses.last, RealtimeConnectionStatus.disconnected);
  });

  test(
    'repeated connect with same token while active does not create socket',
    () async {
      final clients = <FakeStompClient>[];
      final client = StompRealtimeClient(
        url: 'ws://localhost:8080/ws',
        clientFactory: (config) {
          final fake = FakeStompClient(config);
          clients.add(fake);
          return fake;
        },
      );
      addTearDown(client.dispose);

      await client.connect(token: 'secret');
      clients.single.triggerConnect();
      await client.connect(token: 'secret');
      await pumpEventQueue();

      expect(clients, hasLength(1));
      expect(clients.single.activateCount, 1);
    },
  );

  test('connect with new token replaces active socket', () async {
    final clients = <FakeStompClient>[];
    final client = StompRealtimeClient(
      url: 'ws://localhost:8080/ws',
      clientFactory: (config) {
        final fake = FakeStompClient(config);
        clients.add(fake);
        return fake;
      },
    );
    addTearDown(client.dispose);

    await client.connect(token: 'a');
    clients[0].triggerConnect();
    await client.connect(token: 'b');
    clients[1].triggerConnect();
    // Old socket deactivation callback arrives late; must not affect new socket.
    clients[0].triggerWebSocketDone();
    await pumpEventQueue();

    expect(clients, hasLength(2));
    expect(clients[0].deactivateCount, 1);
    expect(clients[1].config.stompConnectHeaders, {
      'Authorization': 'Bearer b',
    });
  });

  test('reconnect uses capped exponential backoff', () async {
    final clients = <FakeStompClient>[];
    final client = StompRealtimeClient(
      url: 'ws://localhost:8080/ws',
      initialDelay: const Duration(milliseconds: 10),
      maxDelay: const Duration(milliseconds: 40),
      clientFactory: (config) {
        final fake = FakeStompClient(config);
        clients.add(fake);
        return fake;
      },
    );
    addTearDown(client.dispose);

    await client.connect(token: 'secret');
    clients[0].triggerConnect();
    clients[0].triggerWebSocketDone(); // schedules reconnect in 10ms
    await Future<void>.delayed(const Duration(milliseconds: 15));
    expect(clients, hasLength(2));

    clients[1].triggerWebSocketDone(); // schedules reconnect in 20ms
    await Future<void>.delayed(const Duration(milliseconds: 15));
    expect(clients, hasLength(2));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(clients, hasLength(3));

    clients[2].triggerWebSocketDone(); // schedules reconnect in 40ms (capped)
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(clients, hasLength(3));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(clients, hasLength(4));

    clients[3].triggerWebSocketDone(); // should stay capped at 40ms
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(clients, hasLength(4));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(clients, hasLength(5));
  });
}

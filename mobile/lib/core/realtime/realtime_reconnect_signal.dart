import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'generated/realtime_reconnect_signal.g.dart';

/// One-way signal: emits (increments) after realtime reconnects.
/// Features listen and refetch current state over REST.
@Riverpod(keepAlive: true)
class RealtimeReconnectSignal extends _$RealtimeReconnectSignal {
  @override
  int build() => 0;

  void notify() => state++;
}

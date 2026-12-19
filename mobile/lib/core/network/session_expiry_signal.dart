import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'generated/session_expiry_signal.g.dart';

/// One-way signal: the Dio interceptor notifies, the session controller listens.
/// Nothing registers or clears callbacks.
@Riverpod(keepAlive: true)
class SessionExpirySignal extends _$SessionExpirySignal {
  @override
  int build() => 0;

  void notify() => state++;
}

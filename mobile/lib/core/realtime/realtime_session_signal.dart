import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'generated/realtime_session_signal.g.dart';

/// One-way signal carrying the signed-in user's id to core realtime.
///
/// The session controller (auth feature) notifies it on sign-in and
/// clears it on sign-out/expiry, so `core` never imports the auth
/// feature while the realtime connection can still follow the session.
@Riverpod(keepAlive: true)
class RealtimeSessionSignal extends _$RealtimeSessionSignal {
  @override
  int? build() => null;

  void setUserId(int? userId) {
    if (state != userId) state = userId;
  }
}

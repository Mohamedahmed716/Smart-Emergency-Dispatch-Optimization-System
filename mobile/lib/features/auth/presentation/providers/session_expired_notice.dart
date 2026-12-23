import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'generated/session_expired_notice.g.dart';

/// Whether the last session end was an expiry (rather than a manual
/// sign-out), so the sign-in screen can show the session-expired banner.
@Riverpod(keepAlive: true)
class SessionExpiredNotice extends _$SessionExpiredNotice {
  @override
  bool build() => false;

  void markExpired() => state = true;

  void clear() => state = false;
}

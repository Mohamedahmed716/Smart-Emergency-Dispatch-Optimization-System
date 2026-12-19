import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/network/session_expiry_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';

part 'generated/session_controller.g.dart';

@Riverpod(keepAlive: true)
class SessionController extends _$SessionController {
  bool _started = false;
  bool _restoring = false;

  @override
  SessionState build() {
    // One-way signal: the Dio interceptor notifies, we end the session here.
    ref.listen(sessionExpirySignalProvider, (_, _) {
      unawaited(expire());
    });
    if (!_started) {
      _started = true;
      // Start after build returns to avoid mutating state during build.
      scheduleMicrotask(() {
        unawaited(bootstrap());
      });
    }
    return const SessionState.restoring();
  }

  /// Restores a stored session, or retries after a failed attempt.
  Future<void> bootstrap() async {
    if (_restoring) return;
    _restoring = true;
    state = const SessionState.restoring();
    try {
      final user = await ref.read(authRepositoryProvider).restoreSession();
      if (!ref.mounted) return;
      if (user == null) {
        state = const SessionState.signedOut();
      } else if (user.role == UserRole.admin) {
        state = const SessionState.unsupportedRole();
      } else {
        state = SessionState.signedIn(user);
      }
    } on UnauthorizedFailure {
      await expire();
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      state = SessionState.restoreFailed(failure);
    } finally {
      _restoring = false;
    }
  }

  Future<void> signOut() async {
    try {
      await ref.read(authRepositoryProvider).signOut();
    } on Failure {
      // Clear local state even when the server cannot be reached.
    }
    await expire();
  }

  /// Called by the expiry signal on 401 and by local sign-out.
  Future<void> expire() async {
    await ref.read(authRepositoryProvider).clearLocalSession();
    if (!ref.mounted) return;
    if (state is SessionSignedOut) return;
    state = const SessionState.signedOut();
  }
}

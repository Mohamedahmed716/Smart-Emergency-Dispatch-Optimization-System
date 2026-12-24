import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/network/session_expiry_signal.dart';
import 'package:smart_dispatch_mobile/core/realtime/realtime_session_signal.dart';
import 'package:smart_dispatch_mobile/features/auth/data/auth_providers.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_expired_notice.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';

part 'generated/session_controller.g.dart';

@Riverpod(keepAlive: true)
class SessionController extends _$SessionController {
  bool _started = false;
  bool _restoring = false;
  int _generation = 0;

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
  ///
  /// Capture the generation before awaiting restore so sign-in, sign-out,
  /// expiry and unsupported-role transitions invalidate stale restore results.
  Future<void> bootstrap() async {
    if (_restoring) return;
    if (state is SessionSignedIn || state is SessionUnsupportedRole) return;
    final generation = _generation;
    _restoring = true;
    state = const SessionState.restoring();
    try {
      final user = await ref.read(authRepositoryProvider).restoreSession();
      if (!ref.mounted || generation != _generation) return;
      if (state is SessionSignedIn || state is SessionUnsupportedRole) return;
      if (user == null) {
        state = const SessionState.signedOut();
      } else {
        completeSignIn(user);
      }
    } on UnauthorizedFailure {
      if (!ref.mounted || generation != _generation) return;
      await expire();
    } on Failure catch (failure) {
      if (!ref.mounted || generation != _generation) return;
      state = SessionState.restoreFailed(failure);
    } finally {
      _restoring = false;
    }
  }

  /// Marks an already-authenticated user as signed in.
  ///
  /// This transition increments the generation. Returns false for roles that
  /// can only see the unsupported screen.
  bool completeSignIn(User user) {
    _generation++;
    ref.read(sessionExpiredNoticeProvider.notifier).clear();
    if (user.role == UserRole.admin) {
      state = const SessionState.unsupportedRole();
      return false;
    }
    state = SessionState.signedIn(user);
    ref.read(realtimeSessionSignalProvider.notifier).setUserId(user.id);
    return true;
  }

  /// Ends the session immediately; server and storage cleanup are best effort.
  Future<void> signOut() {
    final repo = ref.read(authRepositoryProvider);
    _generation++;
    ref.read(sessionExpiredNoticeProvider.notifier).clear();
    ref.read(realtimeSessionSignalProvider.notifier).setUserId(null);
    if (ref.mounted && state is! SessionSignedOut) {
      state = const SessionState.signedOut();
    }
    unawaited(_finishSignOut(repo));
    return Future<void>.value();
  }

  /// Called by the expiry signal on 401 and by local sign-out.
  Future<void> expire() {
    final repo = ref.read(authRepositoryProvider);
    _generation++;
    ref.read(sessionExpiredNoticeProvider.notifier).markExpired();
    ref.read(realtimeSessionSignalProvider.notifier).setUserId(null);
    if (ref.mounted && state is! SessionSignedOut) {
      state = const SessionState.signedOut();
    }
    unawaited(_clearLocalSession(repo));
    return Future<void>.value();
  }

  Future<void> _finishSignOut(AuthRepository repo) async {
    try {
      // Repository signOut owns local clearing and best-effort server revocation.
      await repo.signOut();
    } catch (_) {
      // Storage/server cleanup is best-effort; the UI state is already signed out.
    }
  }

  Future<void> _clearLocalSession(AuthRepository repo) async {
    try {
      await repo.clearLocalSession();
    } catch (_) {
      // Ignore local clear failures; the UI is already signed out.
    }
  }
}

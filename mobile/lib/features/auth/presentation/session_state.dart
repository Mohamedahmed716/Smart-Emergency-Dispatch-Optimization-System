import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';

/// Signed-in/restoring state of the local session.
sealed class SessionState {
  const SessionState();

  const factory SessionState.restoring() = SessionRestoring;
  const factory SessionState.restoreFailed(Failure failure) =
      SessionRestoreFailed;
  const factory SessionState.signedOut() = SessionSignedOut;
  const factory SessionState.signedIn(User user) = SessionSignedIn;
  const factory SessionState.unsupportedRole() = SessionUnsupportedRole;
}

final class SessionRestoring extends SessionState {
  const SessionRestoring();
}

final class SessionRestoreFailed extends SessionState {
  const SessionRestoreFailed(this.failure);

  final Failure failure;
}

final class SessionSignedOut extends SessionState {
  const SessionSignedOut();
}

final class SessionSignedIn extends SessionState {
  const SessionSignedIn(this.user);

  final User user;
}

final class SessionUnsupportedRole extends SessionState {
  const SessionUnsupportedRole();
}

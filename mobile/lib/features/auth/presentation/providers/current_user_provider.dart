import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';

part 'generated/current_user_provider.g.dart';

/// The signed-in user, or null when there is no active session.
@Riverpod(keepAlive: true)
User? currentUser(Ref ref) {
  final session = ref.watch(sessionControllerProvider);
  return switch (session) {
    SessionSignedIn(:final user) => user,
    _ => null,
  };
}

/// Signed-in user's id. Per-user providers watch this so they reset on user change.
@Riverpod(keepAlive: true)
int? currentUserId(Ref ref) => ref.watch(currentUserProvider)?.id;

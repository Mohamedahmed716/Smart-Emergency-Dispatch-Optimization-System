import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';

abstract interface class AuthRepository {
  /// Returns null when no token is stored; throws a failure on a bad token.
  Future<User?> restoreSession();

  /// Revokes the token on the server, then clears it locally either way.
  Future<void> signOut();

  /// Used when a 401 ends the session without a user action.
  Future<void> clearLocalSession();
}

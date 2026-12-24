import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';

abstract interface class AuthRepository {
  /// Signs in and returns the authenticated user.
  Future<User> signIn({required String email, required String password});

  /// Creates an account and returns the authenticated user.
  Future<User> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  });

  /// Returns null when no token is stored; throws a failure on a bad token.
  Future<User?> restoreSession();

  /// Clears the local token and best-effort revokes the server session.
  /// Server logout may continue after this future completes.
  Future<void> signOut();

  /// Used when a 401 ends the session without a user action.
  Future<void> clearLocalSession();
}

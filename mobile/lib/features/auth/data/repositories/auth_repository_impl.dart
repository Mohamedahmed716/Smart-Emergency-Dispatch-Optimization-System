import 'dart:async';

import 'package:smart_dispatch_mobile/core/error/guard_request.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';

final class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote, this._tokenStore);

  final AuthRemoteDataSource _remote;
  final TokenStore _tokenStore;

  @override
  Future<User> signIn({required String email, required String password}) =>
      guardRequest(() async {
        final response = await _remote.signIn(email: email, password: password);
        final user = response.toUser();
        await _tokenStore.save(response.token);
        return user;
      });

  @override
  Future<User> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) => guardRequest(() async {
    final response = await _remote.signUp(
      name: name,
      email: email,
      password: password,
      role: role,
    );
    final user = response.toUser();
    await _tokenStore.save(response.token);
    return user;
  });

  @override
  Future<User?> restoreSession() => guardRequest(() async {
    final token = await _tokenStore.read();
    if (token == null || token.isEmpty) return null;
    final user = await _remote.currentUser();
    return user.toEntity();
  });

  @override
  Future<void> signOut() async {
    String? token;
    try {
      token = await _tokenStore.read();
    } catch (_) {
      // The UI can still sign out without a successful read.
    }

    try {
      await _tokenStore.clear();
    } catch (_) {
      // Keep the server call best-effort, while the controller owns UI state.
      token = null;
    }

    if (token == null || token.isEmpty) return;

    // Server revocation is best-effort. It may finish after sign-out returns.
    unawaited(_remote.signOut(token: token).catchError((_) {}));
  }

  @override
  Future<void> clearLocalSession() => _tokenStore.clear();
}

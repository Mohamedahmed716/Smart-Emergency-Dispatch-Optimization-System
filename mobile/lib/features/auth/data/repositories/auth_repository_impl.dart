import 'package:smart_dispatch_mobile/core/error/guard_request.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';
import 'package:smart_dispatch_mobile/features/auth/data/data_sources/auth_remote_data_source.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/repositories/auth_repository.dart';

final class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote, this._tokenStore);

  final AuthRemoteDataSource _remote;
  final TokenStore _tokenStore;

  @override
  Future<User?> restoreSession() => guardRequest(() async {
    final token = await _tokenStore.read();
    if (token == null || token.isEmpty) return null;
    final user = await _remote.currentUser();
    return user.toEntity();
  });

  @override
  Future<void> signOut() => guardRequest(() async {
    try {
      await _remote.signOut();
    } finally {
      await _tokenStore.clear();
    }
  });

  @override
  Future<void> clearLocalSession() => _tokenStore.clear();
}

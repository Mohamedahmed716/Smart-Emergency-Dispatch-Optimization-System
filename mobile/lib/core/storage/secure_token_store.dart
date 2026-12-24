import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';

final class SecureTokenStore implements TokenStore {
  const SecureTokenStore({this._storage = const FlutterSecureStorage()});

  static const _tokenKey = 'smart_dispatch.access_token.v1';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _tokenKey);

  @override
  Future<void> save(String token) =>
      _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _tokenKey);
}

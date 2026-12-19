import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/storage/secure_token_store.dart';

part 'generated/token_store.g.dart';

/// Plugin-agnostic access to the persisted access token.
abstract interface class TokenStore {
  Future<String?> read();

  Future<void> save(String token);

  Future<void> clear();
}

@Riverpod(keepAlive: true)
TokenStore tokenStore(Ref ref) => const SecureTokenStore();

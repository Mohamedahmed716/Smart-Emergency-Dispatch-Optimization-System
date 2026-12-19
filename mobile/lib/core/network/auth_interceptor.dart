import 'package:dio/dio.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';

/// Attaches the access token to every non-public request.
///
/// Public auth requests (login/register) must set `Options(extra: {'public': true})`
/// so a 401 like INVALID_CREDENTIALS is returned to the caller instead of ending
/// the local session. There is no refresh token: a rejected token ends the session.
final class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({required this.tokenStore, required this.onSessionExpired});

  final TokenStore tokenStore;
  final void Function() onSessionExpired;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra['public'] != true) {
      final token = await tokenStore.read();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final rejected = err.response?.statusCode == 401;
    if (rejected &&
        request.extra['public'] != true &&
        request.headers['Authorization'] != null) {
      onSessionExpired();
    }
    handler.next(err);
  }
}

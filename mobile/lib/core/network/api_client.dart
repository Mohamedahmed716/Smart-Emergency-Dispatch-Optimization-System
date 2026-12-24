import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/config/app_config.dart';
import 'package:smart_dispatch_mobile/core/network/auth_interceptor.dart';
import 'package:smart_dispatch_mobile/core/network/debug_logging_interceptor.dart';
import 'package:smart_dispatch_mobile/core/network/session_expiry_signal.dart';
import 'package:smart_dispatch_mobile/core/storage/token_store.dart';

part 'generated/api_client.g.dart';

@Riverpod(keepAlive: true)
Dio apiClient(Ref ref) {
  final config = ref.watch(appConfigProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: config.normalizedApiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );
  dio.interceptors.add(
    AuthInterceptor(
      tokenStore: ref.watch(tokenStoreProvider),
      onSessionExpired: () =>
          ref.read(sessionExpirySignalProvider.notifier).notify(),
    ),
  );
  if (kDebugMode) {
    dio.interceptors.add(const DebugLoggingInterceptor());
  }
  ref.onDispose(dio.close);
  return dio;
}

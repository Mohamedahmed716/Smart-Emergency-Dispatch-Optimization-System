import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:smart_dispatch_mobile/core/config/server_url_override.dart';

part 'generated/app_config.g.dart';

/// Values fixed at build time with `--dart-define-from-file`.
final class AppConfig {
  const AppConfig({required this.apiBaseUrl, this.orsApiKey = ''});

  factory AppConfig.fromEnvironment() => AppConfig(
    apiBaseUrl: const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:8080',
    ),
    orsApiKey: const String.fromEnvironment('ORS_API_KEY'),
  );

  final String apiBaseUrl;
  final String orsApiKey;

  String get normalizedApiBaseUrl =>
      apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');

  bool get hasRoutingKey => orsApiKey.trim().isNotEmpty;
}

@Riverpod(keepAlive: true)
AppConfig appConfig(Ref ref) {
  final base = AppConfig.fromEnvironment();
  // A runtime override (see ServerUrlOverride) replaces only the
  // backend address; build-time values such as the routing key stay.
  final override = ref.watch(serverUrlOverrideProvider);
  if (override == null || override.isEmpty) return base;
  return AppConfig(apiBaseUrl: override, orsApiKey: base.orsApiKey);
}

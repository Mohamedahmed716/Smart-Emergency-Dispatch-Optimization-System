import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dispatch_mobile/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('uses the backend default when no defines are supplied', () {
      final config = AppConfig.fromEnvironment();

      expect(config.apiBaseUrl, 'http://localhost:8080');
      expect(config.orsApiKey, isEmpty);
      expect(config.hasRoutingKey, isFalse);
    });

    test('normalizes trailing slashes in the base URL', () {
      const config = AppConfig(apiBaseUrl: 'http://192.168.1.5:8080///');

      expect(config.normalizedApiBaseUrl, 'http://192.168.1.5:8080');
    });

    test('enables routing only with a non-empty ORS key', () {
      expect(const AppConfig(apiBaseUrl: 'http://api').hasRoutingKey, isFalse);
      expect(
        const AppConfig(
          apiBaseUrl: 'http://api',
          orsApiKey: '   ',
        ).hasRoutingKey,
        isFalse,
      );
      expect(
        const AppConfig(
          apiBaseUrl: 'http://api',
          orsApiKey: 'key',
        ).hasRoutingKey,
        isTrue,
      );
    });
  });
}

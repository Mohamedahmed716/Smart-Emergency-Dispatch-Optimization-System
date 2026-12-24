import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_dispatch_mobile/core/config/app_config.dart';
import 'package:smart_dispatch_mobile/core/config/server_url_override.dart';
import 'package:smart_dispatch_mobile/core/network/api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('normalizeServerUrl', () {
    test('empty input clears the override', () {
      expect(normalizeServerUrl(null), isNull);
      expect(normalizeServerUrl(''), isNull);
      expect(normalizeServerUrl('  '), isNull);
    });

    test('adds http scheme and strips trailing slashes', () {
      expect(
        normalizeServerUrl('192.168.137.1:8080'),
        'http://192.168.137.1:8080',
      );
      expect(
        normalizeServerUrl(' http://192.168.137.1:8080/ '),
        'http://192.168.137.1:8080',
      );
      expect(
        normalizeServerUrl('https://example.com:8443//'),
        'https://example.com:8443',
      );
    });
  });

  test('override replaces the effective backend address live', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // No override: the build-time default applies.
    expect(
      container.read(appConfigProvider).normalizedApiBaseUrl,
      'http://localhost:8080',
    );

    await container
        .read(serverUrlOverrideProvider.notifier)
        .set('192.168.137.1:8080');

    expect(
      container.read(serverUrlOverrideProvider),
      'http://192.168.137.1:8080',
    );
    expect(
      container.read(appConfigProvider).normalizedApiBaseUrl,
      'http://192.168.137.1:8080',
    );
    expect(
      container.read(apiClientProvider).options.baseUrl,
      'http://192.168.137.1:8080',
    );

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(serverUrlOverrideStorageKey),
      'http://192.168.137.1:8080',
    );

    // Clearing falls back to the build-time address everywhere.
    await container.read(serverUrlOverrideProvider.notifier).set(null);

    expect(container.read(serverUrlOverrideProvider), isNull);
    expect(
      container.read(appConfigProvider).normalizedApiBaseUrl,
      'http://localhost:8080',
    );
    expect(prefs.getString(serverUrlOverrideStorageKey), isNull);
  });
}

import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'generated/server_url_override.g.dart';

/// SharedPreferences key holding the runtime backend address override.
const String serverUrlOverrideStorageKey = 'server_url_override';

String? _seededServerUrl;

/// Seeds the override synchronously before `runApp` (called once from
/// `main()` after the stored value has been read), so the effective
/// backend address is correct from the very first request instead of
/// flipping once an async load completes.
void seedServerUrlOverride(String? url) => _seededServerUrl = url;

/// Runtime backend address override for demo/local networks.
///
/// The backend laptop's LAN address changes per network, and a release
/// APK is built before that address is known, so the address must be
/// settable on the device without rebuilding. `null` means "use the
/// build-time address" (`API_BASE_URL`).
@Riverpod(keepAlive: true)
class ServerUrlOverride extends _$ServerUrlOverride {
  @override
  String? build() => _seededServerUrl;

  /// Persists [url] (normalized, or `null` to clear the override) and
  /// publishes it so `appConfigProvider` — and, through it, the API
  /// client and realtime client — switch to the new address live.
  Future<void> set(String? url) async {
    final normalized = normalizeServerUrl(url);
    final prefs = await SharedPreferences.getInstance();
    if (normalized == null) {
      await prefs.remove(serverUrlOverrideStorageKey);
    } else {
      await prefs.setString(serverUrlOverrideStorageKey, normalized);
    }
    _seededServerUrl = normalized;
    state = normalized;
  }
}

/// Normalizes a user-entered backend address: trims whitespace, adds
/// `http://` when no scheme is present, and strips trailing slashes.
/// Returns `null` for empty input.
String? normalizeServerUrl(String? raw) {
  var value = raw?.trim() ?? '';
  if (value.isEmpty) return null;
  if (!value.contains('://')) value = 'http://$value';
  return value.replaceFirst(RegExp(r'/+$'), '');
}

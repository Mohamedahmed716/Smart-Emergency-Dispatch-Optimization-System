import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'generated/app_preferences.g.dart';

/// Persisted appearance preferences: theme mode and locale.
typedef AppPreferencesState = ({ThemeMode themeMode, Locale? locale});

@Riverpod(keepAlive: true)
class AppPreferences extends _$AppPreferences {
  static const String _themeModeKey = 'app_theme_mode';
  static const String _localeKey = 'app_locale';

  @override
  AppPreferencesState build() {
    unawaited(_load());
    return (themeMode: ThemeMode.system, locale: null);
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    final themeName = prefs.getString(_themeModeKey);
    final localeCode = prefs.getString(_localeKey);
    state = (
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == themeName,
        orElse: () => ThemeMode.system,
      ),
      locale: localeCode == null ? null : Locale(localeCode),
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = (themeMode: mode, locale: state.locale);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, mode.name);
  }

  Future<void> setLocale(Locale? locale) async {
    state = (themeMode: state.themeMode, locale: locale);
    final prefs = await SharedPreferences.getInstance();
    if (locale == null) {
      await prefs.remove(_localeKey);
    } else {
      await prefs.setString(_localeKey, locale.languageCode);
    }
  }
}

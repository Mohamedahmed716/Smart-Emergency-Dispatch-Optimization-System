import 'package:material_ui/material_ui.dart';

/// A tone used to show severity without relying on colour alone.
typedef SeverityTone = ({Color color, Color onColor, IconData icon});

/// The single seed and the tokens derived from it.
///
/// Light and dark are two schemes from the same seed, not inverted copies.
/// Severity colours are functional data colours: they belong on markers and
/// badges, never as decoration. Their labels live in AppLocalizations.
abstract final class AppTheme {
  static const Color seed = Color(0xFF0B57D0);
  static const double contrastLevel = 0.5;

  static ColorScheme colorScheme(Brightness brightness) => ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    contrastLevel: contrastLevel,
  );

  static ThemeData light() => _theme(Brightness.light);

  static ThemeData dark() => _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final scheme = colorScheme(brightness);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: AppTypography.textTheme,
      scaffoldBackgroundColor: scheme.surface,
    );
  }
}

/// Layout rhythm on a 4 dp grid and Material touch-sizing.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const double touchTarget = 48;

  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusPill = 999;
}

/// Material 3 type roles, left on the system face and in `sp` so the Android
/// font-size setting is respected. Map overlays use title, body and label.
abstract final class AppTypography {
  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontSize: 57,
      height: 64 / 57,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.25,
    ),
    displayMedium: TextStyle(
      fontSize: 45,
      height: 52 / 45,
      fontWeight: FontWeight.w400,
    ),
    displaySmall: TextStyle(
      fontSize: 36,
      height: 44 / 36,
      fontWeight: FontWeight.w400,
    ),
    headlineLarge: TextStyle(
      fontSize: 32,
      height: 40 / 32,
      fontWeight: FontWeight.w400,
    ),
    headlineMedium: TextStyle(
      fontSize: 28,
      height: 36 / 28,
      fontWeight: FontWeight.w400,
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      height: 32 / 24,
      fontWeight: FontWeight.w400,
    ),
    titleLarge: TextStyle(
      fontSize: 22,
      height: 28 / 22,
      fontWeight: FontWeight.w400,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 24 / 16,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.15,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.1,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      height: 24 / 16,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.5,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.25,
    ),
    bodySmall: TextStyle(
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.4,
    ),
    labelLarge: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.1,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      height: 16 / 11,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
    ),
  );
}

/// Severity is 1 (lowest) to 5 (most urgent). Each level has a distinct icon
/// so colour is never the only signal, including for colour-blind users.
abstract final class AppSeverityStyle {
  static const Color _onLightFill = Color(0xFFFFFFFF);
  static const Color _onDarkFill = Color(0xFF101418);

  static SeverityTone of(int severity, Brightness brightness) {
    final light = brightness == Brightness.light;
    final onFill = light ? _onLightFill : _onDarkFill;
    return switch (severity) {
      1 => (
        color: light ? const Color(0xFF256B2A) : const Color(0xFF4A9E7A),
        onColor: onFill,
        icon: Icons.arrow_downward,
      ),
      2 => (
        color: light ? const Color(0xFF4A7500) : const Color(0xFF7FB239),
        onColor: onFill,
        icon: Icons.remove,
      ),
      3 => (
        color: light ? const Color(0xFF925D00) : const Color(0xFFE0A316),
        onColor: onFill,
        icon: Icons.arrow_upward,
      ),
      4 => (
        color: light ? const Color(0xFFB23C00) : const Color(0xFFFF7043),
        onColor: onFill,
        icon: Icons.warning_amber,
      ),
      5 => (
        color: light ? const Color(0xFFA31515) : const Color(0xFFFF5252),
        onColor: onFill,
        icon: Icons.emergency,
      ),
      _ => throw ArgumentError.value(
        severity,
        'severity',
        'must be between 1 and 5',
      ),
    };
  }
}

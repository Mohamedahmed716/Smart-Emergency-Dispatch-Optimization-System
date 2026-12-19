import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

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
      extensions: <ThemeExtension<dynamic>>[
        AppSeverityStyles.forBrightness(brightness),
      ],
    );
  }
}

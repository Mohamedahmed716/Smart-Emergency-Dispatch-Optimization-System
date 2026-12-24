import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';

/// Visual treatment for one severity level.
///
/// The icon makes severity clear without relying on colour alone.
@immutable
class SeverityStyle {
  const SeverityStyle({
    required this.color,
    required this.onColor,
    required this.icon,
  });

  final Color color;
  final Color onColor;
  final IconData icon;

  SeverityStyle lerp(SeverityStyle other, double t) => SeverityStyle(
    color: Color.lerp(color, other.color, t) ?? color,
    onColor: Color.lerp(onColor, other.onColor, t) ?? onColor,
    icon: t < 0.5 ? icon : other.icon,
  );
}

/// Theme extension holding a style for every severity level.
@immutable
class AppSeverityStyles extends ThemeExtension<AppSeverityStyles> {
  const AppSeverityStyles({
    required this.level1,
    required this.level2,
    required this.level3,
    required this.level4,
    required this.level5,
  });

  // Colours come from the design-system severity tokens; the Material
  // icons are transitional until every screen uses SeverityIndicator.
  factory AppSeverityStyles.forBrightness(Brightness brightness) {
    final light = brightness == Brightness.light;
    final onFill = light ? _onLightFill : _onDarkFill;
    return AppSeverityStyles(
      level1: SeverityStyle(
        color: light ? const Color(0xFF5F6B78) : const Color(0xFFA9B4C2),
        onColor: onFill,
        icon: Icons.arrow_downward,
      ),
      level2: SeverityStyle(
        color: light ? const Color(0xFF6F6435) : const Color(0xFFC9BC6A),
        onColor: onFill,
        icon: Icons.remove,
      ),
      level3: SeverityStyle(
        color: light ? const Color(0xFF8A5800) : const Color(0xFFE8B04A),
        onColor: onFill,
        icon: Icons.arrow_upward,
      ),
      level4: SeverityStyle(
        color: light ? const Color(0xFFA8420C) : const Color(0xFFF59A62),
        onColor: onFill,
        icon: Icons.warning_amber,
      ),
      level5: SeverityStyle(
        color: light ? const Color(0xFFA81B12) : const Color(0xFFFF8078),
        onColor: onFill,
        icon: Icons.emergency,
      ),
    );
  }

  static const Color _onLightFill = Color(0xFFFFFFFF);
  static const Color _onDarkFill = Color(0xFF0E141B);

  final SeverityStyle level1;
  final SeverityStyle level2;
  final SeverityStyle level3;
  final SeverityStyle level4;
  final SeverityStyle level5;

  SeverityStyle styleFor(Severity severity) => switch (severity.value) {
    1 => level1,
    2 => level2,
    3 => level3,
    4 => level4,
    5 => level5,
    _ => throw StateError('Unhandled severity: ${severity.value}'),
  };

  @override
  AppSeverityStyles copyWith({
    SeverityStyle? level1,
    SeverityStyle? level2,
    SeverityStyle? level3,
    SeverityStyle? level4,
    SeverityStyle? level5,
  }) => AppSeverityStyles(
    level1: level1 ?? this.level1,
    level2: level2 ?? this.level2,
    level3: level3 ?? this.level3,
    level4: level4 ?? this.level4,
    level5: level5 ?? this.level5,
  );

  @override
  AppSeverityStyles lerp(AppSeverityStyles? other, double t) {
    if (other == null || identical(this, other)) return this;
    return AppSeverityStyles(
      level1: level1.lerp(other.level1, t),
      level2: level2.lerp(other.level2, t),
      level3: level3.lerp(other.level3, t),
      level4: level4.lerp(other.level4, t),
      level5: level5.lerp(other.level5, t),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';

/// Design-system colour tokens (`v2.color.*` in Penpot).
///
/// One field set serves both themes: a field holds the light value in the
/// light theme and the `night*` value in the dark theme, so widgets never
/// branch on brightness.
@immutable
final class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.ink2,
    required this.line,
    required this.action,
    required this.onAction,
    required this.actionPressed,
    required this.danger,
    required this.success,
    required this.sev1,
    required this.sev2,
    required this.sev3,
    required this.sev4,
    required this.sev5,
    required this.mapLand,
    required this.mapStreet,
    required this.accuracy,
    required this.accuracyHalo,
    required this.scrimStrong,
    required this.scrimMedium,
    required this.scrimSoft,
  });

  factory AppColors.forBrightness(Brightness brightness) =>
      brightness == Brightness.light ? AppColors.light : AppColors.dark;

  static const AppColors light = AppColors(
    bg: Color(0xFFEEF0F3),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF111A24),
    ink2: Color(0xFF48535F),
    line: Color(0xFFC5CCD5),
    action: Color(0xFF17457A),
    onAction: Color(0xFFFFFFFF),
    actionPressed: Color(0xFF0F2F55),
    danger: Color(0xFFA81B12),
    success: Color(0xFF1D6B47),
    sev1: Color(0xFF5F6B78),
    sev2: Color(0xFF6F6435),
    sev3: Color(0xFF8A5800),
    sev4: Color(0xFFA8420C),
    sev5: Color(0xFFA81B12),
    mapLand: Color(0xFFE2E6EA),
    mapStreet: Color(0xFFFFFFFF),
    accuracy: Color(0x2417457A),
    accuracyHalo: Color(0x2917457A),
    scrimStrong: Color(0x99111A24),
    scrimMedium: Color(0x73111A24),
    scrimSoft: Color(0x1F111A24),
  );

  static const AppColors dark = AppColors(
    bg: Color(0xFF0E141B),
    surface: Color(0xFF18212B),
    ink: Color(0xFFF1F4F7),
    ink2: Color(0xFFA7B2BF),
    line: Color(0xFF34404D),
    action: Color(0xFF8CBBF2),
    onAction: Color(0xFF0E141B),
    actionPressed: Color(0xFF8CBBF2),
    danger: Color(0xFFFF8078),
    success: Color(0xFF6FCB9F),
    sev1: Color(0xFFA9B4C2),
    sev2: Color(0xFFC9BC6A),
    sev3: Color(0xFFE8B04A),
    sev4: Color(0xFFF59A62),
    sev5: Color(0xFFFF8078),
    mapLand: Color(0xFF1B242E),
    mapStreet: Color(0xFF2E3945),
    accuracy: Color(0x248CBBF2),
    accuracyHalo: Color(0x298CBBF2),
    scrimStrong: Color(0x99000000),
    scrimMedium: Color(0x4D000000),
    scrimSoft: Color(0x1F000000),
  );

  final Color bg;
  final Color surface;
  final Color ink;
  final Color ink2;
  final Color line;
  final Color action;
  final Color onAction;
  final Color actionPressed;
  final Color danger;
  final Color success;
  final Color sev1;
  final Color sev2;
  final Color sev3;
  final Color sev4;
  final Color sev5;
  final Color mapLand;
  final Color mapStreet;
  final Color accuracy;
  final Color accuracyHalo;
  final Color scrimStrong;
  final Color scrimMedium;
  final Color scrimSoft;

  /// The level colour for [severity] in the current theme.
  Color colorForSeverity(Severity severity) => switch (severity.value) {
    1 => sev1,
    2 => sev2,
    3 => sev3,
    4 => sev4,
    5 => sev5,
    _ => throw StateError('Unhandled severity: ${severity.value}'),
  };

  @override
  AppColors copyWith({
    Color? bg,
    Color? surface,
    Color? ink,
    Color? ink2,
    Color? line,
    Color? action,
    Color? onAction,
    Color? actionPressed,
    Color? danger,
    Color? success,
    Color? sev1,
    Color? sev2,
    Color? sev3,
    Color? sev4,
    Color? sev5,
    Color? mapLand,
    Color? mapStreet,
    Color? accuracy,
    Color? accuracyHalo,
    Color? scrimStrong,
    Color? scrimMedium,
    Color? scrimSoft,
  }) => AppColors(
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    ink: ink ?? this.ink,
    ink2: ink2 ?? this.ink2,
    line: line ?? this.line,
    action: action ?? this.action,
    onAction: onAction ?? this.onAction,
    actionPressed: actionPressed ?? this.actionPressed,
    danger: danger ?? this.danger,
    success: success ?? this.success,
    sev1: sev1 ?? this.sev1,
    sev2: sev2 ?? this.sev2,
    sev3: sev3 ?? this.sev3,
    sev4: sev4 ?? this.sev4,
    sev5: sev5 ?? this.sev5,
    mapLand: mapLand ?? this.mapLand,
    mapStreet: mapStreet ?? this.mapStreet,
    accuracy: accuracy ?? this.accuracy,
    accuracyHalo: accuracyHalo ?? this.accuracyHalo,
    scrimStrong: scrimStrong ?? this.scrimStrong,
    scrimMedium: scrimMedium ?? this.scrimMedium,
    scrimSoft: scrimSoft ?? this.scrimSoft,
  );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null || identical(this, other)) return this;
    Color lerpColor(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return AppColors(
      bg: lerpColor(bg, other.bg),
      surface: lerpColor(surface, other.surface),
      ink: lerpColor(ink, other.ink),
      ink2: lerpColor(ink2, other.ink2),
      line: lerpColor(line, other.line),
      action: lerpColor(action, other.action),
      onAction: lerpColor(onAction, other.onAction),
      actionPressed: lerpColor(actionPressed, other.actionPressed),
      danger: lerpColor(danger, other.danger),
      success: lerpColor(success, other.success),
      sev1: lerpColor(sev1, other.sev1),
      sev2: lerpColor(sev2, other.sev2),
      sev3: lerpColor(sev3, other.sev3),
      sev4: lerpColor(sev4, other.sev4),
      sev5: lerpColor(sev5, other.sev5),
      mapLand: lerpColor(mapLand, other.mapLand),
      mapStreet: lerpColor(mapStreet, other.mapStreet),
      accuracy: lerpColor(accuracy, other.accuracy),
      accuracyHalo: lerpColor(accuracyHalo, other.accuracyHalo),
      scrimStrong: lerpColor(scrimStrong, other.scrimStrong),
      scrimMedium: lerpColor(scrimMedium, other.scrimMedium),
      scrimSoft: lerpColor(scrimSoft, other.scrimSoft),
    );
  }
}

/// Convenience access for widgets: `context.appColors`.
extension AppColorsContext on BuildContext {
  AppColors get appColors {
    final colors = Theme.of(this).extension<AppColors>();
    if (colors == null) throw StateError('AppColors is missing from the theme');
    return colors;
  }
}

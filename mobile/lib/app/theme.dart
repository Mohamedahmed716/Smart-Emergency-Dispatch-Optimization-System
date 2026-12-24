import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

/// Builds light and dark [ThemeData] from the design-system tokens in
/// `core/theme`. Both themes expose the same token names; dark values are
/// the Penpot `night*` tokens.
abstract final class AppTheme {
  static ThemeData light() => _theme(Brightness.light);

  static ThemeData dark() => _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final colors = AppColors.forBrightness(brightness);
    final styles = AppTextStyles.standard;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.action,
      onPrimary: colors.onAction,
      primaryContainer: colors.bg,
      onPrimaryContainer: colors.action,
      secondary: colors.ink2,
      onSecondary: colors.surface,
      secondaryContainer: colors.bg,
      onSecondaryContainer: colors.ink,
      tertiary: colors.success,
      onTertiary: colors.surface,
      tertiaryContainer: colors.bg,
      onTertiaryContainer: colors.success,
      error: colors.danger,
      onError: colors.onAction,
      errorContainer: colors.bg,
      onErrorContainer: colors.danger,
      surface: colors.surface,
      onSurface: colors.ink,
      onSurfaceVariant: colors.ink2,
      surfaceContainerHighest: colors.line,
      surfaceContainerHigh: colors.bg,
      surfaceContainer: colors.surface,
      surfaceContainerLow: colors.surface,
      surfaceContainerLowest: colors.surface,
      outline: colors.line,
      outlineVariant: colors.line,
      shadow: colors.ink,
      scrim: colors.scrimMedium,
      inverseSurface: colors.ink,
      onInverseSurface: colors.surface,
      inversePrimary: colors.action,
      surfaceTint: colors.surface,
    );

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.control),
    );
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.card),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: AppTypography.textTheme,
      scaffoldBackgroundColor: colors.bg,
      canvasColor: colors.surface,
      dividerColor: colors.line,
      disabledColor: colors.ink2.withValues(alpha: 0.38),
      extensions: <ThemeExtension<dynamic>>[
        colors,
        styles,
        AppSeverityStyles.forBrightness(brightness),
      ],
      appBarTheme: AppBarThemeData(
        backgroundColor: colors.surface,
        foregroundColor: colors.ink,
        surfaceTintColor: colors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: styles.heading.copyWith(color: colors.ink),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape.copyWith(side: BorderSide(color: colors.line)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return colors.line;
            if (states.contains(WidgetState.pressed)) {
              return colors.actionPressed;
            }
            return colors.action;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return colors.ink2;
            return colors.onAction;
          }),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) return colors.scrimSoft;
            return null;
          }),
          shape: WidgetStateProperty.all(controlShape),
          minimumSize: WidgetStateProperty.all(
            const Size(64, AppSpacing.controlHeight),
          ),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          ),
          textStyle: WidgetStateProperty.all(styles.label.copyWith()),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return colors.ink2;
            return colors.ink;
          }),
          side: WidgetStateProperty.all(BorderSide(color: colors.line)),
          backgroundColor: WidgetStateProperty.all(colors.surface),
          shape: WidgetStateProperty.all(controlShape),
          minimumSize: WidgetStateProperty.all(
            const Size(64, AppSpacing.controlHeight),
          ),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          ),
          textStyle: WidgetStateProperty.all(styles.label.copyWith()),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return colors.ink2;
            return colors.action;
          }),
          shape: WidgetStateProperty.all(controlShape),
          minimumSize: WidgetStateProperty.all(
            const Size(48, AppSpacing.controlHeight),
          ),
          textStyle: WidgetStateProperty.all(styles.label.copyWith()),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return colors.ink2;
            return colors.ink;
          }),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 14,
        ),
        // gapPadding 0: labels sit above the fields (no floating-label
        // notch), and the decorator would otherwise add the default 4dp
        // gapPadding to the 16dp content padding, rendering text at 20dp.
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.line),
          gapPadding: 0,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.line),
          gapPadding: 0,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.action, width: 1.5),
          gapPadding: 0,
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.danger),
          gapPadding: 0,
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          borderSide: BorderSide(color: colors.danger, width: 1.5),
          gapPadding: 0,
        ),
        labelStyle: styles.label.copyWith(color: colors.ink),
        hintStyle: styles.body.copyWith(color: colors.ink2),
        errorStyle: styles.meta.copyWith(color: colors.danger),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: cardShape,
        titleTextStyle: styles.heading.copyWith(color: colors.ink),
        contentTextStyle: styles.body.copyWith(color: colors.ink2),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.ink,
        contentTextStyle: styles.body.copyWith(color: colors.surface),
        actionTextColor: colors.action,
        shape: controlShape,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surface,
        selectedColor: colors.action,
        disabledColor: colors.bg,
        side: BorderSide(color: colors.line),
        shape: controlShape,
        labelStyle: styles.labelTight.copyWith(color: colors.ink),
        secondaryLabelStyle: styles.labelTight.copyWith(color: colors.onAction),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return colors.action;
            return colors.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colors.onAction;
            }
            return colors.ink;
          }),
          side: WidgetStateProperty.all(BorderSide(color: colors.line)),
          shape: WidgetStateProperty.all(controlShape),
          minimumSize: WidgetStateProperty.all(
            const Size(48, AppSpacing.controlHeight),
          ),
          textStyle: WidgetStateProperty.all(styles.labelTight.copyWith()),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.onAction;
          return colors.surface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.action;
          if (states.contains(WidgetState.disabled)) return colors.line;
          return colors.ink2;
        }),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        indicatorColor: colors.scrimSoft,
        labelTextStyle: WidgetStateProperty.all(
          styles.labelTight.copyWith(color: colors.ink),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final color = states.contains(WidgetState.selected)
              ? colors.action
              : colors.ink2;
          return IconThemeData(color: color);
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.action),
      dividerTheme: DividerThemeData(color: colors.line, thickness: 1),
      listTileTheme: ListTileThemeData(
        textColor: colors.ink,
        iconColor: colors.ink2,
        titleTextStyle: styles.body.copyWith(color: colors.ink),
        subtitleTextStyle: styles.meta.copyWith(color: colors.ink2),
      ),
    );
  }
}

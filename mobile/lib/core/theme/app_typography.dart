import 'package:material_ui/material_ui.dart';

/// Text styles from the design system (`v2/*` in Penpot), in IBM Plex
/// Sans Arabic. The `tight` variants keep the same size and weight at a
/// 1.2 line height for dense components.
///
/// Styles carry no colour: text takes its colour from the ambient
/// `DefaultTextStyle` (the colour scheme) or an explicit `copyWith`.
@immutable
final class AppTextStyles extends ThemeExtension<AppTextStyles> {
  const AppTextStyles({
    required this.figure,
    required this.figureTight,
    required this.title,
    required this.titleTight,
    required this.heading,
    required this.headingTight,
    required this.body,
    required this.bodyTight,
    required this.label,
    required this.labelTight,
    required this.meta,
    required this.metaTight,
    required this.severity,
  });

  static const String fontFamily = 'IBM Plex Sans Arabic';

  static const AppTextStyles standard = AppTextStyles(
    figure: TextStyle(
      fontFamily: fontFamily,
      fontSize: 32,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    figureTight: TextStyle(
      fontFamily: fontFamily,
      fontSize: 32,
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
    title: TextStyle(
      fontFamily: fontFamily,
      fontSize: 24,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    titleTight: TextStyle(
      fontFamily: fontFamily,
      fontSize: 24,
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
    heading: TextStyle(
      fontFamily: fontFamily,
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    headingTight: TextStyle(
      fontFamily: fontFamily,
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
    body: TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.35,
    ),
    bodyTight: TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.2,
    ),
    label: TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    labelTight: TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.2,
    ),
    meta: TextStyle(
      fontFamily: fontFamily,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.35,
    ),
    metaTight: TextStyle(
      fontFamily: fontFamily,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.2,
    ),
    severity: TextStyle(
      fontFamily: fontFamily,
      fontSize: 13,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
  );

  final TextStyle figure;
  final TextStyle figureTight;
  final TextStyle title;
  final TextStyle titleTight;
  final TextStyle heading;
  final TextStyle headingTight;
  final TextStyle body;
  final TextStyle bodyTight;
  final TextStyle label;
  final TextStyle labelTight;
  final TextStyle meta;
  final TextStyle metaTight;
  final TextStyle severity;

  @override
  AppTextStyles copyWith({
    TextStyle? figure,
    TextStyle? figureTight,
    TextStyle? title,
    TextStyle? titleTight,
    TextStyle? heading,
    TextStyle? headingTight,
    TextStyle? body,
    TextStyle? bodyTight,
    TextStyle? label,
    TextStyle? labelTight,
    TextStyle? meta,
    TextStyle? metaTight,
    TextStyle? severity,
  }) => AppTextStyles(
    figure: figure ?? this.figure,
    figureTight: figureTight ?? this.figureTight,
    title: title ?? this.title,
    titleTight: titleTight ?? this.titleTight,
    heading: heading ?? this.heading,
    headingTight: headingTight ?? this.headingTight,
    body: body ?? this.body,
    bodyTight: bodyTight ?? this.bodyTight,
    label: label ?? this.label,
    labelTight: labelTight ?? this.labelTight,
    meta: meta ?? this.meta,
    metaTight: metaTight ?? this.metaTight,
    severity: severity ?? this.severity,
  );

  @override
  AppTextStyles lerp(AppTextStyles? other, double t) {
    if (other == null || identical(this, other)) return this;
    TextStyle lerpStyle(TextStyle a, TextStyle b) =>
        TextStyle.lerp(a, b, t) ?? a;
    return AppTextStyles(
      figure: lerpStyle(figure, other.figure),
      figureTight: lerpStyle(figureTight, other.figureTight),
      title: lerpStyle(title, other.title),
      titleTight: lerpStyle(titleTight, other.titleTight),
      heading: lerpStyle(heading, other.heading),
      headingTight: lerpStyle(headingTight, other.headingTight),
      body: lerpStyle(body, other.body),
      bodyTight: lerpStyle(bodyTight, other.bodyTight),
      label: lerpStyle(label, other.label),
      labelTight: lerpStyle(labelTight, other.labelTight),
      meta: lerpStyle(meta, other.meta),
      metaTight: lerpStyle(metaTight, other.metaTight),
      severity: lerpStyle(severity, other.severity),
    );
  }
}

/// Convenience access for widgets: `context.appTextStyles`.
extension AppTextStylesContext on BuildContext {
  AppTextStyles get appTextStyles {
    final styles = Theme.of(this).extension<AppTextStyles>();
    if (styles == null) {
      throw StateError('AppTextStyles is missing from the theme');
    }
    return styles;
  }
}

/// Material 3 type roles mapped onto the design-system styles. Components
/// that need an exact Penpot style (including the tight variants) read
/// [AppTextStyles] instead of guessing a slot.
abstract final class AppTypography {
  static final TextTheme textTheme = TextTheme(
    displayLarge: AppTextStyles.standard.figure,
    displayMedium: AppTextStyles.standard.figureTight,
    displaySmall: AppTextStyles.standard.title,
    headlineLarge: AppTextStyles.standard.titleTight,
    headlineMedium: AppTextStyles.standard.heading,
    headlineSmall: AppTextStyles.standard.headingTight,
    titleLarge: AppTextStyles.standard.title,
    titleMedium: AppTextStyles.standard.headingTight,
    titleSmall: AppTextStyles.standard.label,
    bodyLarge: AppTextStyles.standard.body,
    bodyMedium: AppTextStyles.standard.meta,
    bodySmall: AppTextStyles.standard.metaTight,
    labelLarge: AppTextStyles.standard.label,
    labelMedium: AppTextStyles.standard.severity,
    labelSmall: AppTextStyles.standard.meta,
  );
}

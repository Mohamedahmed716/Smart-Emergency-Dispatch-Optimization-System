import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

double _luminance(Color color) {
  final channels =
      [
        (color.r * 255).round().clamp(0, 255),
        (color.g * 255).round().clamp(0, 255),
        (color.b * 255).round().clamp(0, 255),
      ].map((value) {
        final channel = value / 255;
        return channel <= 0.04045
            ? channel / 12.92
            : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
      }).toList();
  return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2];
}

double _contrast(Color a, Color b) {
  final aLuminance = _luminance(a);
  final bLuminance = _luminance(b);
  final lighter = math.max(aLuminance, bLuminance);
  final darker = math.min(aLuminance, bLuminance);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('AppTheme', () {
    test('maps the light scheme from the Penpot tokens', () {
      final theme = AppTheme.light();
      expect(theme.scaffoldBackgroundColor, const Color(0xFFEEF0F3));
      expect(theme.colorScheme.primary, const Color(0xFF17457A));
      expect(theme.colorScheme.onPrimary, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.surface, const Color(0xFFFFFFFF));
      expect(theme.colorScheme.onSurface, const Color(0xFF111A24));
      expect(theme.colorScheme.error, const Color(0xFFA81B12));
    });

    test('maps the dark scheme from the night tokens', () {
      final theme = AppTheme.dark();
      expect(theme.scaffoldBackgroundColor, const Color(0xFF0E141B));
      expect(theme.colorScheme.primary, const Color(0xFF8CBBF2));
      expect(theme.colorScheme.onPrimary, const Color(0xFF0E141B));
      expect(theme.colorScheme.surface, const Color(0xFF18212B));
      expect(theme.colorScheme.onSurface, const Color(0xFFF1F4F7));
      expect(theme.colorScheme.error, const Color(0xFFFF8078));
    });

    test('primary colours keep readable contrast in both themes', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        expect(
          _contrast(theme.colorScheme.primary, theme.colorScheme.onPrimary),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(theme.colorScheme.surface, theme.colorScheme.onSurface),
          greaterThanOrEqualTo(4.5),
        );
      }
    });

    test('exposes AppColors and AppTextStyles extensions', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        expect(theme.extension<AppColors>(), isNotNull);
        expect(theme.extension<AppTextStyles>(), isNotNull);
        expect(theme.extension<AppSeverityStyles>(), isNotNull);
      }
      final light = AppTheme.light().extension<AppColors>()!;
      expect(light.colorForSeverity(Severity(1)), const Color(0xFF5F6B78));
      expect(light.colorForSeverity(Severity(5)), const Color(0xFFA81B12));
      final dark = AppTheme.dark().extension<AppColors>()!;
      expect(dark.colorForSeverity(Severity(3)), const Color(0xFFE8B04A));
    });

    test('text styles carry the Penpot sizes, weights and line heights', () {
      final styles = AppTextStyles.standard;
      expect(styles.figure.fontSize, 32);
      expect(styles.figure.fontWeight, FontWeight.w600);
      expect(styles.figure.height, 1.35);
      expect(styles.title.fontSize, 24);
      expect(styles.heading.fontSize, 18);
      expect(styles.body.fontSize, 16);
      expect(styles.body.fontWeight, FontWeight.w400);
      expect(styles.label.fontSize, 14);
      expect(styles.meta.fontSize, 13);
      expect(styles.severity.fontWeight, FontWeight.w700);
      expect(styles.severity.height, 1.2);
      expect(styles.titleTight.height, 1.2);
      expect(styles.figure.fontFamily, 'IBM Plex Sans Arabic');
      expect(AppTypography.textTheme.displayLarge?.fontSize, 32);
      expect(AppTypography.textTheme.labelLarge?.fontSize, 14);
    });
  });

  group('AppSeverityStyles', () {
    for (final brightness in Brightness.values) {
      test('holds a distinct style for every level in ${brightness.name}', () {
        final styles = AppSeverityStyles.forBrightness(brightness);
        final values = [
          for (var severity = 1; severity <= 5; severity++)
            styles.styleFor(Severity(severity)),
        ];

        expect(values.map((style) => style.color).toSet(), hasLength(5));
        expect(values.map((style) => style.icon).toSet(), hasLength(5));
        for (final style in values) {
          expect(
            _contrast(style.color, style.onColor),
            greaterThanOrEqualTo(4.5),
          );
        }
      });
    }

    test('colours match the Penpot severity tokens', () {
      final light = AppSeverityStyles.forBrightness(Brightness.light);
      expect(light.styleFor(Severity(1)).color, const Color(0xFF5F6B78));
      expect(light.styleFor(Severity(2)).color, const Color(0xFF6F6435));
      expect(light.styleFor(Severity(3)).color, const Color(0xFF8A5800));
      expect(light.styleFor(Severity(4)).color, const Color(0xFFA8420C));
      expect(light.styleFor(Severity(5)).color, const Color(0xFFA81B12));
      final dark = AppSeverityStyles.forBrightness(Brightness.dark);
      expect(dark.styleFor(Severity(5)).color, const Color(0xFFFF8078));
    });
  });
}

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/app/theme.dart';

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
  final lighter = aLuminance > bLuminance ? aLuminance : bLuminance;
  final darker = aLuminance > bLuminance ? bLuminance : aLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('AppTheme', () {
    test('generates contrasting light and dark schemes from the seed', () {
      final light = AppTheme.colorScheme(Brightness.light);
      final dark = AppTheme.colorScheme(Brightness.dark);

      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(
        _contrast(light.primary, light.onPrimary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(light.surface, light.onSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(dark.primary, dark.onPrimary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(dark.surface, dark.onSurface),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('uses the derived scheme and full M3 type scale in both themes', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        expect(theme.useMaterial3, isTrue);
        expect(theme.scaffoldBackgroundColor, theme.colorScheme.surface);
        expect(theme.textTheme.displayLarge?.fontSize, 57);
        expect(theme.textTheme.headlineSmall?.fontSize, 24);
        expect(theme.textTheme.titleMedium?.fontWeight, FontWeight.w500);
        expect(theme.textTheme.bodyLarge?.fontSize, 16);
        expect(theme.textTheme.labelSmall?.fontSize, 11);
      }
    });
  });

  group('AppSeverityStyle', () {
    for (final brightness in Brightness.values) {
      test(
        'gives each level a distinct colour and icon in ${brightness.name}',
        () {
          final tones = [
            for (var severity = 1; severity <= 5; severity++)
              AppSeverityStyle.of(severity, brightness),
          ];

          expect(tones.map((tone) => tone.color).toSet(), hasLength(5));
          expect(tones.map((tone) => tone.icon).toSet(), hasLength(5));
          for (final tone in tones) {
            expect(
              _contrast(tone.color, tone.onColor),
              greaterThanOrEqualTo(4.5),
            );
          }
        },
      );
    }

    test('rejects severities outside 1-5', () {
      expect(
        () => AppSeverityStyle.of(0, Brightness.light),
        throwsArgumentError,
      );
      expect(
        () => AppSeverityStyle.of(6, Brightness.dark),
        throwsArgumentError,
      );
    });
  });
}

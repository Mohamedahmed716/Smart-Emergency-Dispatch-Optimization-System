import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/relative_time.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  final now = DateTime(2026, 12, 21, 12, 0, 0);

  Future<AppLocalizations> english() =>
      AppLocalizations.delegate.load(const Locale('en'));

  test('formats each bucket in English', () async {
    final l10n = await english();
    String at(Duration ago) =>
        relativeIncidentTime(now.subtract(ago), l10n, now: now);

    expect(at(Duration.zero), 'Just now');
    expect(at(const Duration(seconds: 30)), 'Just now');
    expect(at(const Duration(minutes: 1)), '1 minute ago');
    expect(at(const Duration(minutes: 42)), '42 minutes ago');
    expect(at(const Duration(hours: 1)), '1 hour ago');
    expect(at(const Duration(hours: 5)), '5 hours ago');
    expect(at(const Duration(days: 1)), '1 day ago');
    expect(at(const Duration(days: 6)), '6 days ago');
  });

  test('treats future timestamps as just now', () async {
    final l10n = await english();

    final result = relativeIncidentTime(
      now.add(const Duration(minutes: 3)),
      l10n,
      now: now,
    );

    expect(result, 'Just now');
  });

  test('falls back to an absolute date after a week', () async {
    final l10n = await english();

    final result = relativeIncidentTime(
      now.subtract(const Duration(days: 8)),
      l10n,
      now: now,
    );

    expect(result, isNot(contains('ago')));
    expect(result, contains('13'));
  });

  test('formats Arabic strings', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('ar'));

    expect(
      relativeIncidentTime(
        now.subtract(const Duration(minutes: 1)),
        l10n,
        now: now,
      ),
      'قبل دقيقة',
    );
    expect(
      relativeIncidentTime(
        now.subtract(const Duration(hours: 2)),
        l10n,
        now: now,
      ),
      'قبل ساعتين',
    );
    expect(
      relativeIncidentTime(
        now.subtract(const Duration(days: 3)),
        l10n,
        now: now,
      ),
      'قبل 3 أيام',
    );
  });
}

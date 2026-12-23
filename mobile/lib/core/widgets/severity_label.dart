import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

String severityLabel(Severity severity, AppLocalizations l10n) =>
    switch (severity.value) {
      1 => l10n.severityMinor,
      2 => l10n.severityLow,
      3 => l10n.severitySerious,
      4 => l10n.severitySevere,
      5 => l10n.severityLifeAtRisk,
      _ => throw StateError('Unhandled severity: ${severity.value}'),
    };

/// The full selector-row sentence for a level (design copy).
String severityDescription(Severity severity, AppLocalizations l10n) =>
    switch (severity.value) {
      1 => l10n.severityMinorDescription,
      2 => l10n.severityLowDescription,
      3 => l10n.severitySeriousDescription,
      4 => l10n.severitySevereDescription,
      5 => l10n.severityLifeAtRisk,
      _ => throw StateError('Unhandled severity: ${severity.value}'),
    };

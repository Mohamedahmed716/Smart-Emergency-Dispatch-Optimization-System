import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

String severityLabel(Severity severity, AppLocalizations l10n) =>
    switch (severity.value) {
      1 => l10n.severityLow,
      2 => l10n.severityMinor,
      3 => l10n.severityModerate,
      4 => l10n.severitySevere,
      5 => l10n.severityCritical,
      _ => throw StateError('Unhandled severity: ${severity.value}'),
    };

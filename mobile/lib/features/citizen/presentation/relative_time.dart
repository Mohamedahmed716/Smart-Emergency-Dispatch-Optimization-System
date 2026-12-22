import 'package:intl/intl.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Short relative time for list rows: just now, minutes, hours or days,
/// falling back to a localized absolute date after a week.
String relativeIncidentTime(
  DateTime at,
  AppLocalizations l10n, {
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final difference = current.difference(at);
  if (difference.isNegative || difference < const Duration(minutes: 1)) {
    return l10n.incidentTimeJustNow;
  }
  if (difference.inMinutes < 60) {
    return l10n.incidentTimeMinutes(difference.inMinutes);
  }
  if (difference.inHours < 24) {
    return l10n.incidentTimeHours(difference.inHours);
  }
  if (difference.inDays < 7) {
    return l10n.incidentTimeDays(difference.inDays);
  }
  return DateFormat.yMMMd(l10n.localeName).add_jm().format(at);
}

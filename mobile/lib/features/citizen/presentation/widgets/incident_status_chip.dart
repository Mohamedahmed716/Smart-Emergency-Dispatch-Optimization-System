import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident_status.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/incident_status_label.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Localized chip for the exact backend incident status.
class IncidentStatusChip extends StatelessWidget {
  const IncidentStatusChip({super.key, required this.status});

  final IncidentStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Chip(label: Text(incidentStatusLabel(status, l10n)));
  }
}

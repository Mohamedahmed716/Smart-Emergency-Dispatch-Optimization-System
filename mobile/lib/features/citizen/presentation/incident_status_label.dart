import 'package:smart_dispatch_mobile/core/domain/incident_status.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

String incidentStatusLabel(IncidentStatus status, AppLocalizations l10n) =>
    switch (status) {
      IncidentStatus.pending => l10n.incidentStatusPending,
      IncidentStatus.assigned => l10n.incidentStatusAssigned,
      IncidentStatus.arrived => l10n.incidentStatusArrived,
      IncidentStatus.resolved => l10n.incidentStatusResolved,
    };

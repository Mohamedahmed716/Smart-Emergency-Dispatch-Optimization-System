import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_badge.dart';
import 'package:smart_dispatch_mobile/features/operator/domain/entities/assignment.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Home card for the operator's active assignment: one tap back into
/// the mission map after backing out of it.
class ActiveMissionCard extends StatelessWidget {
  const ActiveMissionCard({
    super.key,
    required this.assignment,
    required this.onTap,
  });

  final Assignment assignment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final incident = assignment.incident;
    return Card(
      key: const Key('operator-active-mission-card'),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.missionActiveIncident,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                incident.description,
                style: theme.textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  SeverityBadge(severity: incident.severity),
                  FilledButton(
                    key: const Key('operator-view-mission-action'),
                    onPressed: onTap,
                    child: Text(l10n.missionViewMissionAction),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

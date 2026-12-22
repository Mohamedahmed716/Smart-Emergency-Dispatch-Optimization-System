import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/incident_status_chip.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Confirmation shown after the server accepted the report.
class ReportSuccessView extends StatelessWidget {
  const ReportSuccessView({
    super.key,
    required this.incident,
    required this.onDone,
    this.onViewStatus,
  });

  final Incident incident;
  final VoidCallback onDone;
  final VoidCallback? onViewStatus;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      key: const Key('report-success'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                Icons.check_circle_outline,
                size: AppSpacing.xxl,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.reportSuccessTitle,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.reportSuccessMessage, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.lg),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.reportSuccessReference(incident.id),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        l10n.reportStatusLabel,
                        style: theme.textTheme.labelMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      IncidentStatusChip(
                        key: const Key('report-success-status'),
                        status: incident.status,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (onViewStatus != null) ...[
                SizedBox(
                  height: AppSpacing.touchTarget,
                  child: FilledButton(
                    key: const Key('report-success-view-status'),
                    onPressed: onViewStatus,
                    child: Text(l10n.reportViewStatusAction),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              SizedBox(
                height: AppSpacing.touchTarget,
                child: onViewStatus != null
                    ? OutlinedButton(
                        key: const Key('report-success-done'),
                        onPressed: onDone,
                        child: Text(l10n.reportSuccessDoneAction),
                      )
                    : FilledButton(
                        key: const Key('report-success-done'),
                        onPressed: onDone,
                        child: Text(l10n.reportSuccessDoneAction),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

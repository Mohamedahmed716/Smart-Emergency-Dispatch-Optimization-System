import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_card.dart';
import 'package:smart_dispatch_mobile/features/citizen/domain/entities/incident.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Confirmation shown after the server accepted the report (`Report sent`
/// in Penpot).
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
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final paddedId = incident.id.toString().padLeft(4, '0');
    return Padding(
      key: const Key('report-success'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.lg),
          Text(
            l10n.reportSuccessTitle,
            style: styles.title.copyWith(color: colors.ink),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.reportSentSubtitle(paddedId),
            style: styles.body.copyWith(color: colors.ink2),
          ),
          const SizedBox(height: AppSpacing.xl),
          IncidentCard(
            referenceLabel: '#$paddedId',
            severity: incident.severity,
            description: incident.description,
            reportedAt: incident.createdAt,
            assignedAt: incident.assignedAt,
            arrivedAt: incident.arrivedAt,
            resolvedAt: incident.resolvedAt,
          ),
          const Spacer(),
          if (onViewStatus != null) ...[
            AppButton(
              key: const Key('report-success-view-status'),
              label: l10n.reportViewStatusAction,
              onPressed: onViewStatus,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppButton(
            key: const Key('report-success-done'),
            label: l10n.reportBackToHome,
            variant: onViewStatus != null
                ? AppButtonVariant.secondary
                : AppButtonVariant.primary,
            onPressed: onDone,
          ),
        ],
      ),
    );
  }
}

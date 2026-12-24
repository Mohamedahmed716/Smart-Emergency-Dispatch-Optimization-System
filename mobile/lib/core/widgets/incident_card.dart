import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/incident_status_label.dart';
import 'package:smart_dispatch_mobile/core/widgets/response_line.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_indicator.dart';

/// Expanded card for an open incident (surface, line border, radius 12,
/// 16 padding, 12 gaps): reference left, severity indicator right,
/// description, then the response line.
class IncidentCard extends StatelessWidget {
  const IncidentCard({
    super.key,
    required this.referenceLabel,
    required this.severity,
    required this.description,
    required this.reportedAt,
    this.assignedAt,
    this.arrivedAt,
    this.resolvedAt,
    this.onTap,
  });

  final String referenceLabel;
  final Severity severity;
  final String description;
  final DateTime? reportedAt;
  final DateTime? assignedAt;
  final DateTime? arrivedAt;
  final DateTime? resolvedAt;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return _CardSurface(
      fill: colors.surface,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  referenceLabel,
                  style: context.appTextStyles.heading.copyWith(
                    color: colors.ink,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SeverityIndicator(severity: severity),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.appTextStyles.body.copyWith(color: colors.ink),
          ),
          const SizedBox(height: AppSpacing.md),
          ResponseLine(
            reportedAt: reportedAt,
            assignedAt: assignedAt,
            arrivedAt: arrivedAt,
            resolvedAt: resolvedAt,
          ),
        ],
      ),
    );
  }
}

/// Card for a resolved incident: transparent fill with a line border,
/// resolved status line, ink2 description and a plain grey
/// severity-and-time line (16 padding, 8 gaps).
class IncidentCardResolved extends StatelessWidget {
  const IncidentCardResolved({
    super.key,
    required this.description,
    required this.resolvedLabel,
    required this.severityAndTimeLabel,
    this.onTap,
  });

  final String description;
  final String resolvedLabel;
  final String severityAndTimeLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return _CardSurface(
      fill: Colors.transparent,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IncidentStatusLabel(
            kind: IncidentStatusKind.resolved,
            label: resolvedLabel,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.appTextStyles.body.copyWith(color: colors.ink2),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            severityAndTimeLabel,
            style: context.appTextStyles.meta.copyWith(color: colors.ink2),
          ),
        ],
      ),
    );
  }
}

/// Compact row used in the citizen home Recent list (surface, no border,
/// radius 8, 16 horizontal padding): description + relative time at the
/// start, status label at the end.
class RecentRow extends StatelessWidget {
  const RecentRow({
    super.key,
    required this.description,
    required this.relativeLabel,
    required this.statusKind,
    required this.statusLabel,
    this.onTap,
  });

  final String description;
  final String relativeLabel;
  final IncidentStatusKind statusKind;
  final String statusLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.appTextStyles.body.copyWith(
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        relativeLabel,
                        style: context.appTextStyles.meta.copyWith(
                          color: colors.ink2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                IncidentStatusLabel(kind: statusKind, label: statusLabel),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardSurface extends StatelessWidget {
  const _CardSurface({required this.child, required this.fill, this.onTap});

  final Widget child;
  final Color fill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: colors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: child,
        ),
      ),
    );
  }
}

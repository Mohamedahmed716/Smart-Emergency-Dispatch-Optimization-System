import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/response_line.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_indicator.dart';

/// Panel shown over the zoomed-out map when a new assignment arrives.
/// Always on the dark night tokens (even in light theme): nightBg fill,
/// 24/16 padding, 12 gaps — title, night severity indicator, figure
/// distance, ink2 description, night response line, 56-high night
/// action button. Tapping the action opens the mission route.
class AssignmentAlert extends StatelessWidget {
  const AssignmentAlert({
    super.key,
    required this.title,
    required this.severity,
    required this.distanceLabel,
    required this.description,
    required this.openRouteLabel,
    required this.onOpenRoute,
    this.reportedAt,
    this.assignedAt,
  });

  final String title;
  final Severity severity;
  final String distanceLabel;
  final String description;
  final String openRouteLabel;
  final VoidCallback onOpenRoute;
  final DateTime? reportedAt;
  final DateTime? assignedAt;

  @override
  Widget build(BuildContext context) {
    final night = AppColors.dark;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(extensions: [night, AppTextStyles.standard]),
      child: Builder(
        builder: (context) {
          return Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xl,
            ),
            decoration: BoxDecoration(
              color: night.bg,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: context.appTextStyles.title.copyWith(color: night.ink),
                ),
                const SizedBox(height: AppSpacing.md),
                SeverityIndicator(severity: severity),
                const SizedBox(height: AppSpacing.md),
                Text(
                  distanceLabel,
                  style: context.appTextStyles.figure.copyWith(
                    color: night.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  description,
                  style: context.appTextStyles.body.copyWith(color: night.ink2),
                ),
                const SizedBox(height: AppSpacing.md),
                ResponseLine(reportedAt: reportedAt, assignedAt: assignedAt),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: onOpenRoute,
                  style: FilledButton.styleFrom(
                    backgroundColor: night.action,
                    foregroundColor: night.onAction,
                    minimumSize: const Size.fromHeight(56),
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    textStyle: context.appTextStyles.label,
                  ),
                  child: Text(openRouteLabel),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

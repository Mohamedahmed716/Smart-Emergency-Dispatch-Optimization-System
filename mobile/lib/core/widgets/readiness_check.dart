import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

/// One readiness row: precondition label at the start, its status in
/// success/danger at the end, on a surface panel (52 high, radius 8).
class ReadinessCheck extends StatelessWidget {
  const ReadinessCheck({
    super.key,
    required this.label,
    required this.statusLabel,
    required this.ok,
  });

  final String label;
  final String statusLabel;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final statusColor = ok ? colors.success : colors.danger;
    return Container(
      constraints: const BoxConstraints(minHeight: AppSpacing.controlHeight),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: context.appTextStyles.body.copyWith(color: colors.ink),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            statusLabel,
            style: context.appTextStyles.label.copyWith(color: statusColor),
          ),
        ],
      ),
    );
  }
}

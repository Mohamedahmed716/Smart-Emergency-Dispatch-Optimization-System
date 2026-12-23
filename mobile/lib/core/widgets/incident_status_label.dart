import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

/// Duty indicator: a 10dp dot (filled success when on duty, hollow ink2
/// when off) plus a label, 8dp gap, all in success (on) or ink2 (off).
class DutyStatusLabel extends StatelessWidget {
  const DutyStatusLabel({super.key, required this.onDuty, required this.label});

  final bool onDuty;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final color = onDuty ? colors.success : colors.ink2;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: onDuty ? color : null,
            border: onDuty ? null : Border.all(color: color),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(label, style: context.appTextStyles.label.copyWith(color: color)),
      ],
    );
  }
}

/// Lifecycle kinds with design-system status colours and icons.
enum IncidentStatusKind { waiting, assigned, arrived, resolved }

/// Icon + label status line (icon 16, label style, 4dp gap). The label
/// text comes from the caller (localized); kind drives colour and icon.
class IncidentStatusLabel extends StatelessWidget {
  const IncidentStatusLabel({
    super.key,
    required this.kind,
    required this.label,
  });

  final IncidentStatusKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (asset, color) = switch (kind) {
      IncidentStatusKind.waiting => (
        'assets/icons/status_waiting.svg',
        colors.ink2,
      ),
      IncidentStatusKind.assigned => (
        'assets/icons/status_assigned.svg',
        colors.action,
      ),
      IncidentStatusKind.arrived => (
        'assets/icons/status_arrived.svg',
        colors.action,
      ),
      IncidentStatusKind.resolved => (
        'assets/icons/status_resolved.svg',
        colors.success,
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset(
          asset,
          width: 16,
          height: 16,
          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: context.appTextStyles.label.copyWith(color: color)),
      ],
    );
  }
}

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_label.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// The level's exported Penpot icon, tinted with the level colour
/// (or an explicit [color] override, e.g. `onAction` when selected).
class SeverityIcon extends StatelessWidget {
  const SeverityIcon({
    super.key,
    required this.severity,
    this.size = 16,
    this.color,
  });

  final Severity severity;
  final double size;
  final Color? color;

  static String assetFor(Severity severity) =>
      'assets/icons/severity_${severity.value}.svg';

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      assetFor(severity),
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(
        color ?? context.appColors.colorForSeverity(severity),
        BlendMode.srcIn,
      ),
    );
  }
}

/// Boxless severity indicator: icon + label in the level colour over five
/// bars filled to the level.
class SeverityIndicator extends StatelessWidget {
  const SeverityIndicator({super.key, required this.severity});

  final Severity severity;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final color = colors.colorForSeverity(severity);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: severityLabel(severity, l10n),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeverityIcon(severity: severity),
              const SizedBox(width: AppSpacing.xs),
              Text(
                severityLabel(severity, l10n),
                style: context.appTextStyles.severity.copyWith(color: color),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i <= 5; i++) ...[
                if (i > 1) const SizedBox(width: 2),
                Container(
                  width: AppSpacing.lg,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= severity.value ? color : colors.line,
                    borderRadius: BorderRadius.circular(AppRadii.bar),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

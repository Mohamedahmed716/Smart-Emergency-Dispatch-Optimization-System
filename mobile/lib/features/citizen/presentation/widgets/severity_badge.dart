import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/severity_label.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Read-only severity chip with tone colour and icon.
class SeverityBadge extends StatelessWidget {
  const SeverityBadge({super.key, required this.severity});

  final Severity severity;

  @override
  Widget build(BuildContext context) {
    final styles = Theme.of(context).extension<AppSeverityStyles>();
    if (styles == null) {
      throw StateError('AppSeverityStyles is missing from the theme');
    }
    final style = styles.styleFor(severity);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: style.color,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 16, color: style.onColor),
          const SizedBox(width: AppSpacing.xs),
          Text(
            severityLabel(severity, l10n),
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: style.onColor),
          ),
        ],
      ),
    );
  }
}

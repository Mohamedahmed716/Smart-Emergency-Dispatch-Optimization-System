import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_indicator.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_label.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Five-level severity choice: 52-high rows (8dp gaps) with a 20dp icon
/// and the level sentence. The selected row is a solid action fill with
/// `onAction` icon and text; others are surface with a line border.
class SeveritySelector extends StatelessWidget {
  const SeveritySelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final Severity? value;
  final ValueChanged<Severity>? onChanged;
  final bool enabled;

  static const List<int> _levels = [1, 2, 3, 4, 5];

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('severity-picker'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final level in _levels) ...[
          if (level != 1) const SizedBox(height: AppSpacing.sm),
          _SeverityRow(
            severity: Severity(level),
            selected: value == Severity(level),
            enabled: enabled,
            onTap: onChanged == null ? null : () => onChanged!(Severity(level)),
          ),
        ],
      ],
    );
  }
}

class _SeverityRow extends StatelessWidget {
  const _SeverityRow({
    required this.severity,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final Severity severity;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final canTap = enabled ? onTap : null;
    final foreground = selected ? colors.onAction : colors.ink;
    return Semantics(
      key: Key('severity-option-${severity.value}'),
      button: true,
      selected: selected,
      enabled: enabled,
      label: l10n.reportSeverityOptionSemantics(
        severity.value,
        severityLabel(severity, l10n),
      ),
      onTap: canTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.action : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
          side: BorderSide(color: selected ? colors.action : colors.line),
        ),
        child: InkWell(
          onTap: canTap,
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.controlHeight,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              children: [
                SeverityIcon(
                  severity: severity,
                  size: 20,
                  color: selected
                      ? colors.onAction
                      : colors.colorForSeverity(severity),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    severityDescription(severity, l10n),
                    style: context.appTextStyles.body.copyWith(
                      color: foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

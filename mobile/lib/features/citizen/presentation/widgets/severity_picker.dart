import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_severity.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/severity_label.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Five-level severity choice with tone colours, icons and accessible labels.
class SeverityPicker extends StatelessWidget {
  const SeverityPicker({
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
    final styles = Theme.of(context).extension<AppSeverityStyles>();
    if (styles == null) {
      throw StateError('AppSeverityStyles is missing from the theme');
    }
    return Wrap(
      key: const Key('severity-picker'),
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final level in _levels)
          _SeverityOption(
            severity: Severity(level),
            style: styles.styleFor(Severity(level)),
            selected: value == Severity(level),
            enabled: enabled,
            onTap: onChanged == null ? null : () => onChanged!(Severity(level)),
          ),
      ],
    );
  }
}

class _SeverityOption extends StatelessWidget {
  const _SeverityOption({
    required this.severity,
    required this.style,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final Severity severity;
  final SeverityStyle style;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final label = severityLabel(severity, l10n);
    final canTap = enabled ? onTap : null;
    final foreground = selected
        ? style.onColor
        : (enabled ? theme.colorScheme.onSurface : theme.disabledColor);
    final iconColor = selected
        ? style.onColor
        : (enabled ? style.color : theme.disabledColor);
    return Semantics(
      key: Key('severity-option-${severity.value}'),
      button: true,
      selected: selected,
      enabled: enabled,
      label: l10n.reportSeverityOptionSemantics(severity.value, label),
      onTap: canTap,
      excludeSemantics: true,
      child: Material(
        color: selected
            ? style.color
            : theme.colorScheme.surfaceContainerHighest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          side: BorderSide(
            color: selected ? style.color : theme.colorScheme.outlineVariant,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: canTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.touchTarget,
              minWidth: AppSpacing.touchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(style.icon, size: 20, color: iconColor),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

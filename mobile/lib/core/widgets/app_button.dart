import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';

/// Visual variants of the design-system buttons.
enum AppButtonVariant { primary, secondary, destructive }

/// A 52-high design-system button. Heights, radii and colours come from
/// the theme; [loading] shows a 16px spinner beside the label (gap 8)
/// and disables taps.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spinnerColor = switch (variant) {
      AppButtonVariant.primary => colors.onAction,
      AppButtonVariant.secondary => colors.ink,
      AppButtonVariant.destructive => colors.danger,
    };
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loading) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: spinnerColor,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    // Keep the active visual style while loading (Penpot Button loading uses
    // the enabled fill/foreground, not the disabled grey state) and block
    // interaction via IgnorePointer/ExcludeFocus instead of passing null.
    final effectiveOnPressed = loading ? () {} : onPressed;
    final button = switch (variant) {
      AppButtonVariant.primary => FilledButton(
        onPressed: effectiveOnPressed,
        child: child,
      ),
      AppButtonVariant.secondary => OutlinedButton(
        onPressed: effectiveOnPressed,
        child: child,
      ),
      AppButtonVariant.destructive => OutlinedButton(
        onPressed: effectiveOnPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.danger,
          side: BorderSide(color: colors.danger),
        ),
        child: child,
      ),
    };
    if (!loading) return button;
    return Semantics(
      enabled: false,
      label: label,
      child: ExcludeSemantics(
        child: ExcludeFocus(child: IgnorePointer(child: button)),
      ),
    );
  }
}

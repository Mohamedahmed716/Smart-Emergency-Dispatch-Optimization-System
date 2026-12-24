import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

/// One selectable role option, with its Penpot icon asset.
class RoleOption<T> {
  const RoleOption({
    required this.value,
    required this.label,
    required this.description,
    required this.iconAsset,
  });

  final T value;
  final String label;
  final String description;
  final String iconAsset;
}

/// Two 120-high role cards (radius 12, 16 padding, 8 gap): icon 24 on
/// top, heading, meta description. Selected card is a solid action fill
/// with `onAction` content; unselected is surface with a line border.
class RoleChoice<T> extends StatelessWidget {
  const RoleChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final List<RoleOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _RoleCard(
              option: options[i],
              selected: options[i].value == selected,
              enabled: enabled,
              onTap: () => onChanged(options[i].value),
            ),
          ),
        ],
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final RoleOption<dynamic> option;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final foreground = selected ? colors.onAction : colors.ink;
    final secondary = selected ? colors.onAction : colors.ink2;
    final iconColor = selected ? colors.onAction : colors.action;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: option.label,
      onTap: enabled ? onTap : null,
      excludeSemantics: true,
      child: Material(
        color: selected ? colors.action : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: selected ? colors.action : colors.line),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Container(
            constraints: const BoxConstraints(minHeight: 120),
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SvgPicture.asset(
                  option.iconAsset,
                  width: 24,
                  height: 24,
                  colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  option.label,
                  style: context.appTextStyles.heading.copyWith(
                    color: foreground,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  option.description,
                  style: context.appTextStyles.meta.copyWith(color: secondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

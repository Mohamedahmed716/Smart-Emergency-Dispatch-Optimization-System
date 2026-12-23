import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';

/// What a [AppBanner] is about; drives its solid fill colour.
enum AppBannerVariant {
  offline,
  weakGps,
  sendFailed,
  sessionExpired,
  reconnecting,
}

/// Solid notice bar (52 high, radius 8): alert icon 20 and a label at
/// 16dp horizontal padding, 12dp gap. Icon and text use `onAction` on
/// the variant fill (ink2 / sev3 / danger / action / ink in Penpot).
class AppBanner extends StatelessWidget {
  const AppBanner({
    super.key,
    required this.variant,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final AppBannerVariant variant;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final fill = switch (variant) {
      AppBannerVariant.offline => colors.ink2,
      AppBannerVariant.weakGps => colors.sev3,
      AppBannerVariant.sendFailed => colors.danger,
      AppBannerVariant.sessionExpired => colors.action,
      AppBannerVariant.reconnecting => colors.ink,
    };
    return Container(
      constraints: const BoxConstraints(minHeight: AppSpacing.controlHeight),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        children: [
          SvgPicture.asset(
            'assets/icons/banner_alert.svg',
            width: 20,
            height: 20,
            colorFilter: ColorFilter.mode(colors.onAction, BlendMode.srcIn),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: context.appTextStyles.label.copyWith(
                color: colors.onAction,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: AppSpacing.sm),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: colors.onAction,
                minimumSize: const Size(48, AppSpacing.controlHeight),
                padding: EdgeInsets.zero,
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

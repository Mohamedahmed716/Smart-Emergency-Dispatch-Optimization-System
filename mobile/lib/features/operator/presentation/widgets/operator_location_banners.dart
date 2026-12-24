import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Subtle notices about duty location publishing: the "not sending"
/// banner after repeated failures, and the blocked banner (with a
/// recovery action) when permission or services stop the sender.
class OperatorLocationBanners extends StatelessWidget {
  const OperatorLocationBanners({
    super.key,
    required this.showNotSending,
    required this.blockedFailure,
    required this.onRequestPermission,
    required this.onOpenAppSettings,
    required this.onOpenLocationSettings,
  });

  final bool showNotSending;
  final Failure? blockedFailure;
  final VoidCallback onRequestPermission;
  final VoidCallback onOpenAppSettings;
  final VoidCallback onOpenLocationSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final blocked = blockedFailure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showNotSending)
          _BannerCard(
            key: const Key('operator-location-not-sending'),
            icon: Icons.cloud_off_outlined,
            message: l10n.operatorLocationNotSending,
          ),
        if (blocked is LocationServiceDisabledFailure) ...[
          const SizedBox(height: AppSpacing.md),
          _BannerCard(
            key: const Key('operator-location-blocked-service'),
            icon: Icons.location_off_outlined,
            message: l10n.locationServiceDisabledFailure,
            actionLabel: l10n.reportLocationTurnOnAction,
            actionKey: const Key('operator-location-open-location-settings'),
            onAction: onOpenLocationSettings,
          ),
        ],
        if (blocked is LocationPermissionDeniedFailure &&
            blocked.permanently) ...[
          const SizedBox(height: AppSpacing.md),
          _BannerCard(
            key: const Key('operator-location-blocked-permanent'),
            icon: Icons.location_off_outlined,
            message: l10n.reportLocationPermanentlyDenied,
            actionLabel: l10n.reportLocationOpenSettings,
            actionKey: const Key('operator-location-open-app-settings'),
            onAction: onOpenAppSettings,
          ),
        ],
        if (blocked != null &&
            blocked is! LocationServiceDisabledFailure &&
            blocked is! LocationPermissionDeniedFailure) ...[
          const SizedBox(height: AppSpacing.md),
          _BannerCard(
            key: const Key('operator-location-blocked-generic'),
            icon: Icons.location_off_outlined,
            message: failureMessage(blocked, l10n),
          ),
        ],
        if (blocked is LocationPermissionDeniedFailure &&
            !blocked.permanently) ...[
          const SizedBox(height: AppSpacing.md),
          _BannerCard(
            key: const Key('operator-location-blocked-permission'),
            icon: Icons.location_off_outlined,
            message: l10n.locationPermissionDeniedFailure,
            actionLabel: l10n.reportLocationAllowAction,
            actionKey: const Key('operator-location-allow'),
            onAction: onRequestPermission,
          ),
        ],
      ],
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final styles = context.appTextStyles;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: colors.ink2),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: styles.body.copyWith(color: colors.ink),
                ),
              ),
            ],
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              key: actionKey,
              label: actionLabel!,
              variant: AppButtonVariant.secondary,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

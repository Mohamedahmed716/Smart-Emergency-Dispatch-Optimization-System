import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';

/// Shows the design-system confirmation dialog: title, message, then
/// full-width confirm and cancel buttons stacked with 12dp gaps.
/// Resolves to the confirm choice (`false` when dismissed).
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: context.appTextStyles.heading.copyWith(
                color: context.appColors.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              style: context.appTextStyles.body.copyWith(
                color: context.appColors.ink2,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: confirmLabel,
              variant: destructive
                  ? AppButtonVariant.destructive
                  : AppButtonVariant.primary,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: cancelLabel,
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

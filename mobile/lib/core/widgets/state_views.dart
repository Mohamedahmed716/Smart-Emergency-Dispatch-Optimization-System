import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Wraps a skeleton that mirrors the real content of the calling screen.
///
/// Screens own the shape of their skeleton; this widget only adds the
/// animation and an accessible loading label.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, required this.skeleton, this.label});

  final Widget skeleton;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: label ?? l10n.loading,
      child: Skeletonizer(key: const Key('loading-skeleton'), child: skeleton),
    );
  }
}

/// Design-system empty state: centred title, message and a 220-wide
/// action button, with 32/24 padding and 8dp gaps. No icon.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.appTextStyles.heading.copyWith(color: colors.ink),
          ),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: context.appTextStyles.body.copyWith(color: colors.ink2),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: 220,
              child: AppButton(label: actionLabel!, onPressed: onAction),
            ),
          ],
        ],
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.message, this.onRefresh});

  final String message;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return EmptyState(
      title: message,
      actionLabel: onRefresh == null ? null : l10n.retry,
      onAction: onRefresh,
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.failure, required this.onRetry});

  final Failure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.error_outline, size: AppSpacing.xxxl, color: colors.danger),
        const SizedBox(height: AppSpacing.lg),
        Text(
          l10n.errorTitle,
          textAlign: TextAlign.center,
          style: context.appTextStyles.heading.copyWith(color: colors.ink),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          failureMessage(failure, l10n),
          textAlign: TextAlign.center,
          style: context.appTextStyles.body.copyWith(color: colors.ink2),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(label: l10n.retry, onPressed: onRetry),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Inline in a scrollable list the height is unbounded: keep the
        // shrink-wrapped column. In a bounded slot (a full screen, an
        // Expanded area, a RefreshIndicator child) centre the content
        // inside a padded scroll view instead, so it stays on screen
        // when the viewport is short or the text is scaled up, and
        // pull-to-refresh can still be triggered from it.
        if (!constraints.maxHeight.isFinite || !constraints.maxWidth.isFinite) {
          return content;
        }
        final minHeight = constraints.maxHeight - AppSpacing.xl * 2;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: minHeight < 0 ? 0 : minHeight,
            ),
            child: Center(child: content),
          ),
        );
      },
    );
  }
}

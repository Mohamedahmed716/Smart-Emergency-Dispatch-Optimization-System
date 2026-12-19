import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';
import 'package:skeletonizer/skeletonizer.dart';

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

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.message, this.onRefresh});

  final String message;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.inbox_outlined, size: AppSpacing.xxl),
        const SizedBox(height: AppSpacing.md),
        Text(message, textAlign: TextAlign.center),
        if (onRefresh != null) ...[
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: AppSpacing.touchTarget,
            child: OutlinedButton(
              onPressed: onRefresh,
              child: Text(l10n.retry),
            ),
          ),
        ],
      ],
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.error_outline, size: AppSpacing.xxl),
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.errorTitle,
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(failureMessage(failure, l10n), textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: AppSpacing.touchTarget,
          child: FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
        ),
      ],
    );
  }
}

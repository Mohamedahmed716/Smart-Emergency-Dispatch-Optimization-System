import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/state_views.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/session_state.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionControllerProvider);
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;

    return Scaffold(
      key: const Key('splash-screen'),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: switch (state) {
            SessionRestoreFailed(:final failure) => ErrorView(
              key: const Key('splash-error'),
              failure: failure,
              onRetry: () =>
                  ref.read(sessionControllerProvider.notifier).bootstrap(),
            ),
            // Session restore has no content to skeletonize; show its status.
            _ => Semantics(
              key: const Key('splash-restoring'),
              label: l10n.restoringSession,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.appTitle,
                    style: styles.title.copyWith(color: colors.ink),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    l10n.restoringSession,
                    style: styles.body.copyWith(color: colors.ink2),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          },
        ),
      ),
    );
  }
}

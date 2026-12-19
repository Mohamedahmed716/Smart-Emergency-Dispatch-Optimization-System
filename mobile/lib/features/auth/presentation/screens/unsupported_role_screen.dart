import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class UnsupportedRoleScreen extends ConsumerWidget {
  const UnsupportedRoleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: const Key('unsupported-role-screen'),
      appBar: AppBar(title: Text(l10n.unsupportedRoleTitle)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Text(
                l10n.unsupportedRoleMessage,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: AppSpacing.touchTarget,
              child: OutlinedButton(
                onPressed: () =>
                    ref.read(sessionControllerProvider.notifier).signOut(),
                child: Text(l10n.signOut),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Signs the current user out. Shared across role homes.
class SignOutButton extends ConsumerWidget {
  const SignOutButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      key: const Key('sign-out-button'),
      tooltip: l10n.signOut,
      icon: const Icon(Icons.logout),
      onPressed: () => ref.read(sessionControllerProvider.notifier).signOut(),
    );
  }
}

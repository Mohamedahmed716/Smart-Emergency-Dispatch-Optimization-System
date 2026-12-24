import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/config/server_url_override.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_text_field.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Shows the backend-address dialog used to point this install at a
/// backend on the local network (demo day: the backend laptop's LAN
/// address is only known on site, after the APK was built).
///
/// Saving publishes the override live — the API and realtime clients
/// rebuild against the new address — and persists it across restarts.
/// Clearing the field (or "Use default") falls back to the build-time
/// `API_BASE_URL`.
Future<void> showServerAddressDialog(BuildContext context) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => const _ServerAddressDialog(),
  );
  if (saved != true || !context.mounted) return;
  final l10n = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l10n.serverAddressSaved)));
}

class _ServerAddressDialog extends ConsumerStatefulWidget {
  const _ServerAddressDialog();

  @override
  ConsumerState<_ServerAddressDialog> createState() =>
      _ServerAddressDialogState();
}

class _ServerAddressDialogState extends ConsumerState<_ServerAddressDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(serverUrlOverrideProvider) ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(String? value) async {
    try {
      await ref.read(serverUrlOverrideProvider.notifier).set(value);
    } catch (_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.unexpectedFailure)));
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Dialog(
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
              l10n.serverAddressLabel,
              style: context.appTextStyles.heading.copyWith(
                color: context.appColors.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              fieldKey: const Key('server-address-field'),
              label: l10n.serverAddressLabel,
              hint: l10n.serverAddressHint,
              controller: _controller,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              autofillHints: const [],
              onFieldSubmitted: (_) => unawaited(_save(_controller.text)),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              key: const Key('server-address-save'),
              label: l10n.commonSave,
              onPressed: () => unawaited(_save(_controller.text)),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              key: const Key('server-address-use-default'),
              label: l10n.serverAddressUseDefault,
              variant: AppButtonVariant.secondary,
              onPressed: () => unawaited(_save(null)),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: l10n.commonCancel,
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}

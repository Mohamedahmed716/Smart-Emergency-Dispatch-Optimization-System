import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:smart_dispatch_mobile/core/preferences/app_preferences.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/account_row.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_segmented_control.dart';
import 'package:smart_dispatch_mobile/core/config/app_config.dart';
import 'package:smart_dispatch_mobile/core/widgets/language_switch.dart';
import 'package:smart_dispatch_mobile/core/widgets/server_address_dialog.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/current_user_provider.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_controller.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Shared Settings screen for Citizen and Operator shells.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    required this.bottomNavigationBar,
    this.signOutEnabled = true,
    this.signOutDisabledHint,
    this.onConfirmSignOut,
  });

  final Widget bottomNavigationBar;
  final bool signOutEnabled;
  final String? signOutDisabledHint;
  final Future<bool> Function(BuildContext context)? onConfirmSignOut;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _version = '1.0.0';

  @override
  void initState() {
    super.initState();
    unawaited(_loadVersion());
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      if (info.version.isNotEmpty) {
        setState(() => _version = info.version);
      }
    } catch (_) {
      // Keep default version string if platform info is unavailable in tests.
    }
  }

  Future<void> _signOut() async {
    final confirm = widget.onConfirmSignOut;
    if (confirm != null) {
      final ok = await confirm(context);
      if (!ok || !mounted) return;
    }
    await ref.read(sessionControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final user = ref.watch(currentUserProvider);
    final serverAddress = ref.watch(appConfigProvider).normalizedApiBaseUrl;
    final prefs = ref.watch(appPreferencesProvider);
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);

    final roleLabel = switch (user?.role) {
      UserRole.operator => l10n.roleOperator,
      UserRole.citizen || UserRole.admin || null => l10n.roleCitizen,
    };

    final currentLocale =
        prefs.locale ??
        Localizations.maybeLocaleOf(context) ??
        const Locale('en');

    return Scaffold(
      key: const Key('settings-screen'),
      body: SafeArea(
        // The settings content scrolls when it exceeds the viewport
        // (small screens, large text); sign-out stays pinned below it.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.settingsTitle,
                      style: styles.title.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (user != null) ...[
                      AccountRow(
                        name: user.name,
                        email: user.email,
                        roleLabel: roleLabel,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                    Text(
                      l10n.settingsThemeLabel,
                      style: styles.label.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppSegmentedControl<ThemeMode>(
                      options: [
                        SegmentOption(
                          value: ThemeMode.system,
                          label: l10n.settingsThemeSystem,
                        ),
                        SegmentOption(
                          value: ThemeMode.light,
                          label: l10n.settingsThemeLight,
                        ),
                        SegmentOption(
                          value: ThemeMode.dark,
                          label: l10n.settingsThemeDark,
                        ),
                      ],
                      selected: prefs.themeMode,
                      onChanged: (mode) =>
                          unawaited(prefsNotifier.setThemeMode(mode)),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      l10n.settingsLanguageLabel,
                      style: styles.label.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: LanguageSwitch(
                        locale: currentLocale,
                        onChanged: (locale) =>
                            unawaited(prefsNotifier.setLocale(locale)),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      l10n.serverAddressLabel,
                      style: styles.label.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        key: const Key('settings-server-address'),
                        onPressed: () =>
                            unawaited(showServerAddressDialog(context)),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: styles.meta,
                        ),
                        child: Text(serverAddress),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      l10n.settingsAppVersion(_version),
                      style: styles.meta.copyWith(color: colors.ink2),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(
                    key: const Key('sign-out-button'),
                    label: l10n.signOut,
                    variant: AppButtonVariant.destructive,
                    onPressed: widget.signOutEnabled ? _signOut : null,
                  ),
                  if (!widget.signOutEnabled &&
                      widget.signOutDisabledHint != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      widget.signOutDisabledHint!,
                      style: styles.meta.copyWith(color: colors.ink2),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: widget.bottomNavigationBar,
    );
  }
}

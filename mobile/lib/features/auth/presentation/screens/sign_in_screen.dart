import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/preferences/app_preferences.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_banner.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_text_field.dart';
import 'package:smart_dispatch_mobile/core/widgets/language_switch.dart';
import 'package:smart_dispatch_mobile/core/widgets/server_address_dialog.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/auth_submit_result.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/session_expired_notice.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/sign_in_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/routes/auth_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Sign-in screen (`Sign in` in Penpot): language switch, title and
/// subtitle, email/password fields, inline failure text and submit.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  // Intentionally retained after a failed submit so the user can retry.
  // It is never stored in provider state and is cleared on success.
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    unawaited(_submitAndClearOnSuccess());
  }

  Future<void> _submitAndClearOnSuccess() async {
    final result = await ref
        .read(signInControllerProvider.notifier)
        .submit(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
    // Only a supported signed-in session may discard the local password.
    if (!mounted || result != AuthSubmitResult.signedIn) return;
    _passwordController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final state = ref.watch(signInControllerProvider);
    final isLoading = state.isLoading;
    final prefs = ref.watch(appPreferencesProvider);
    final currentLocale =
        prefs.locale ??
        Localizations.maybeLocaleOf(context) ??
        const Locale('en');
    final expired = ref.watch(sessionExpiredNoticeProvider);
    final error = state.hasError && !state.isLoading ? state.error : null;
    final errorMessage = error == null
        ? null
        : error is Failure
        ? failureMessage(error, l10n)
        : l10n.unexpectedFailure;

    return Scaffold(
      key: const Key('sign-in-screen'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: LanguageSwitch(
                        locale: currentLocale,
                        onChanged: (locale) => unawaited(
                          ref
                              .read(appPreferencesProvider.notifier)
                              .setLocale(locale),
                        ),
                      ),
                    ),
                    // Backend address override: reachable before sign-in
                    // so a phone can be pointed at the demo backend
                    // (backend laptop's LAN address) without a rebuild.
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        key: const Key('sign-in-server-address'),
                        onPressed: () =>
                            unawaited(showServerAddressDialog(context)),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: styles.meta,
                        ),
                        child: Text(l10n.serverAddressLabel),
                      ),
                    ),
                    if (expired) ...[
                      const SizedBox(height: AppSpacing.lg),
                      AppBanner(
                        variant: AppBannerVariant.sessionExpired,
                        message: l10n.sessionExpiredBanner,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      l10n.signInTitle,
                      style: styles.title.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      l10n.signInSubtitle,
                      style: styles.body.copyWith(color: colors.ink2),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppTextField(
                      fieldKey: const Key('sign-in-email-field'),
                      label: l10n.signInEmailLabel,
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      enabled: !isLoading,
                      validator: (value) => _validateEmail(value, l10n),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppPasswordField(
                      fieldKey: const Key('sign-in-password-field'),
                      label: l10n.signInPasswordLabel,
                      controller: _passwordController,
                      enabled: !isLoading,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      validator: (value) => _validatePassword(value, l10n),
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        errorMessage,
                        key: const Key('sign-in-error'),
                        textAlign: TextAlign.center,
                        style: styles.meta.copyWith(color: colors.danger),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      key: const Key('sign-in-submit'),
                      label: l10n.signInSubmit,
                      loading: isLoading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        key: const Key('sign-in-go-to-sign-up'),
                        onPressed: isLoading
                            ? null
                            : () => const SignUpRoute().go(context),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          alignment: AlignmentDirectional.center,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: styles.label,
                        ),
                        child: Text(
                          '${l10n.signInNoAccountPrompt} ${l10n.signInSignUpAction}',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String? _validateEmail(String? value, AppLocalizations l10n) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return l10n.fieldRequired;
  if (email.length > 190) return l10n.emailTooLong;
  final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  if (!emailPattern.hasMatch(email)) return l10n.emailInvalid;
  return null;
}

String? _validatePassword(String? value, AppLocalizations l10n) {
  final password = value ?? '';
  if (password.isEmpty) return l10n.fieldRequired;
  if (password.length < 6 || password.length > 100) {
    return l10n.passwordLengthRule;
  }
  return null;
}

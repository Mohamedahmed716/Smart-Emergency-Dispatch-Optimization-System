import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/preferences/app_preferences.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_text_field.dart';
import 'package:smart_dispatch_mobile/core/widgets/language_switch.dart';
import 'package:smart_dispatch_mobile/core/widgets/role_choice.dart';
import 'package:smart_dispatch_mobile/core/widgets/server_address_dialog.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/auth_submit_result.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/sign_up_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/routes/auth_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Register screen (`Register` in Penpot): language switch, title and
/// subtitle, role choice cards, name/email/password fields and submit.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  // Intentionally retained after a failed submit so the user can retry.
  // It is never stored in provider state and is cleared on success.
  final _passwordController = TextEditingController();
  UserRole _role = UserRole.citizen;

  @override
  void dispose() {
    _nameController.dispose();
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
        .read(signUpControllerProvider.notifier)
        .submit(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          role: _role,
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
    final state = ref.watch(signUpControllerProvider);
    final isLoading = state.isLoading;
    final prefs = ref.watch(appPreferencesProvider);
    final currentLocale =
        prefs.locale ??
        Localizations.maybeLocaleOf(context) ??
        const Locale('en');
    final error = state.hasError && !state.isLoading ? state.error : null;
    final errorMessage = error == null
        ? null
        : error is Failure
        ? failureMessage(error, l10n)
        : l10n.unexpectedFailure;

    return Scaffold(
      key: const Key('sign-up-screen'),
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
                    // Backend address override: reachable before
                    // sign-up so a phone can be pointed at the demo
                    // backend without a rebuild.
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        key: const Key('sign-up-server-address'),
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
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      l10n.signUpTitle,
                      style: styles.title.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      l10n.signUpSubtitle,
                      style: styles.body.copyWith(color: colors.ink2),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    RoleChoice<UserRole>(
                      key: const Key('sign-up-role-selector'),
                      options: [
                        RoleOption<UserRole>(
                          value: UserRole.citizen,
                          label: l10n.signUpRoleCitizen,
                          description: l10n.signUpRoleCitizenDescription,
                          iconAsset: 'assets/icons/role_citizen.svg',
                        ),
                        RoleOption<UserRole>(
                          value: UserRole.operator,
                          label: l10n.signUpRoleOperator,
                          description: l10n.signUpRoleOperatorDescription,
                          iconAsset: 'assets/icons/role_operator.svg',
                        ),
                      ],
                      selected: _role,
                      enabled: !isLoading,
                      onChanged: (role) => setState(() => _role = role),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppTextField(
                      fieldKey: const Key('sign-up-name-field'),
                      label: l10n.signUpNameLabel,
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      enabled: !isLoading,
                      validator: (value) => _validateName(value, l10n),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppTextField(
                      fieldKey: const Key('sign-up-email-field'),
                      label: l10n.signUpEmailLabel,
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      enabled: !isLoading,
                      validator: (value) => _validateEmail(value, l10n),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppPasswordField(
                      fieldKey: const Key('sign-up-password-field'),
                      label: l10n.signUpPasswordLabel,
                      controller: _passwordController,
                      enabled: !isLoading,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      onFieldSubmitted: (_) => _submit(),
                      validator: (value) => _validatePassword(value, l10n),
                    ),
                    if (errorMessage != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        errorMessage,
                        key: const Key('sign-up-error'),
                        textAlign: TextAlign.center,
                        style: styles.meta.copyWith(color: colors.danger),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      key: const Key('sign-up-submit'),
                      label: l10n.signUpSubmit,
                      loading: isLoading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Align(
                      alignment: Alignment.center,
                      child: TextButton(
                        key: const Key('sign-up-go-to-sign-in'),
                        onPressed: isLoading
                            ? null
                            : () => const SignInRoute().go(context),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          alignment: AlignmentDirectional.center,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: styles.label,
                        ),
                        child: Text(
                          '${l10n.signUpHaveAccountPrompt} ${l10n.signUpSignInAction}',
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

String? _validateName(String? value, AppLocalizations l10n) {
  final name = value?.trim() ?? '';
  if (name.isEmpty) return l10n.fieldRequired;
  if (name.length > 120) return l10n.nameTooLong;
  return null;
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

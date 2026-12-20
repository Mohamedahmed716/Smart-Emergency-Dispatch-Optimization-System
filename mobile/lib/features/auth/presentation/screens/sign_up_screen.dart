import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/features/auth/domain/entities/user_role.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/auth_submit_result.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/sign_up_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/routes/auth_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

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
    final state = ref.watch(signUpControllerProvider);
    final isLoading = state.isLoading;

    ref.listen(signUpControllerProvider, (_, next) {
      if (next.hasError && !next.isLoading) {
        final error = next.error;
        final message = error is Failure
            ? failureMessage(error, l10n)
            : l10n.unexpectedFailure;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    });

    return Scaffold(
      key: const Key('sign-up-screen'),
      appBar: AppBar(title: Text(l10n.signUpTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('sign-up-name-field'),
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: l10n.signUpNameLabel,
                      ),
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      enabled: !isLoading,
                      validator: (value) => _validateName(value, l10n),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('sign-up-email-field'),
                      controller: _emailController,
                      decoration: InputDecoration(
                        labelText: l10n.signUpEmailLabel,
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      enabled: !isLoading,
                      validator: (value) => _validateEmail(value, l10n),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('sign-up-password-field'),
                      controller: _passwordController,
                      decoration: InputDecoration(
                        labelText: l10n.signUpPasswordLabel,
                      ),
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      enabled: !isLoading,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (value) => _validatePassword(value, l10n),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    InputDecorator(
                      decoration: InputDecoration(
                        labelText: l10n.signUpRoleLabel,
                        border: const OutlineInputBorder(),
                        enabled: !isLoading,
                      ),
                      child: SegmentedButton<UserRole>(
                        key: const Key('sign-up-role-selector'),
                        segments: [
                          ButtonSegment<UserRole>(
                            value: UserRole.citizen,
                            label: Text(l10n.signUpRoleCitizen),
                          ),
                          ButtonSegment<UserRole>(
                            value: UserRole.operator,
                            label: Text(l10n.signUpRoleOperator),
                          ),
                        ],
                        selected: {_role},
                        onSelectionChanged: isLoading
                            ? null
                            : (selection) {
                                setState(() {
                                  _role = selection.first;
                                });
                              },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      height: AppSpacing.touchTarget,
                      child: FilledButton(
                        key: const Key('sign-up-submit'),
                        onPressed: isLoading ? null : _submit,
                        child: isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(l10n.signUpSubmit),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      children: [
                        Text(l10n.signUpHaveAccountPrompt),
                        TextButton(
                          key: const Key('sign-up-go-to-sign-in'),
                          onPressed: isLoading
                              ? null
                              : () => const SignInRoute().go(context),
                          child: Text(l10n.signUpSignInAction),
                        ),
                      ],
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

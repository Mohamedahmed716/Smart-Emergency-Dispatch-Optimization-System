import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/auth_submit_result.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/providers/sign_in_controller.dart';
import 'package:smart_dispatch_mobile/features/auth/presentation/routes/auth_routes.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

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
    final state = ref.watch(signInControllerProvider);
    final isLoading = state.isLoading;

    ref.listen(signInControllerProvider, (_, next) {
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
      key: const Key('sign-in-screen'),
      appBar: AppBar(title: Text(l10n.signInTitle)),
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
                      key: const Key('sign-in-email-field'),
                      controller: _emailController,
                      decoration: InputDecoration(
                        labelText: l10n.signInEmailLabel,
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      enabled: !isLoading,
                      validator: (value) => _validateEmail(value, l10n),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      key: const Key('sign-in-password-field'),
                      controller: _passwordController,
                      decoration: InputDecoration(
                        labelText: l10n.signInPasswordLabel,
                      ),
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      enabled: !isLoading,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (value) => _validatePassword(value, l10n),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    SizedBox(
                      height: AppSpacing.touchTarget,
                      child: FilledButton(
                        key: const Key('sign-in-submit'),
                        onPressed: isLoading ? null : _submit,
                        child: isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(l10n.signInSubmit),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      children: [
                        Text(l10n.signInNoAccountPrompt),
                        TextButton(
                          key: const Key('sign-in-go-to-sign-up'),
                          onPressed: isLoading
                              ? null
                              : () => const SignUpRoute().go(context),
                          child: Text(l10n.signInSignUpAction),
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

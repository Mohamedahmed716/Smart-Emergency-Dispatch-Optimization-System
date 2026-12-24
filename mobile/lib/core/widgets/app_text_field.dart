import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Label above the field (label style, ink), 4dp gap, then a 52-high
/// input with 16dp horizontal padding. Colours come from the theme's
/// input decoration.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.fieldKey,
    this.hint,
    this.controller,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.enabled = true,
    this.textCapitalization = TextCapitalization.none,
    this.onFieldSubmitted,
  });

  final String label;
  final Key? fieldKey;
  final String? hint;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: context.appTextStyles.label.copyWith(
            color: context.appColors.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          key: fieldKey,
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          enabled: enabled,
          textCapitalization: textCapitalization,
          maxLines: 1,
          onFieldSubmitted: onFieldSubmitted,
          style: context.appTextStyles.body.copyWith(
            color: context.appColors.ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            constraints: const BoxConstraints(
              minHeight: AppSpacing.controlHeight,
            ),
          ),
        ),
      ],
    );
  }
}

/// Password field with a Show/Hide action at the end of the input.
class AppPasswordField extends StatefulWidget {
  const AppPasswordField({
    super.key,
    required this.label,
    this.fieldKey,
    this.controller,
    this.validator,
    this.enabled = true,
    this.textInputAction,
    this.autofillHints,
    this.onFieldSubmitted,
  });

  final String label;
  final Key? fieldKey;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final bool enabled;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  State<AppPasswordField> createState() => _AppPasswordFieldState();
}

class _AppPasswordFieldState extends State<AppPasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.label,
          style: context.appTextStyles.label.copyWith(
            color: context.appColors.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          key: widget.fieldKey,
          controller: widget.controller,
          validator: widget.validator,
          enabled: widget.enabled,
          obscureText: !_visible,
          textInputAction: widget.textInputAction,
          autofillHints: widget.autofillHints,
          onFieldSubmitted: widget.onFieldSubmitted,
          style: context.appTextStyles.body.copyWith(
            color: context.appColors.ink,
          ),
          decoration: InputDecoration(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.controlHeight,
            ),
            // The Show/Hide button box is flush with the field's end
            // edge, with equal 16dp padding on both sides inside the
            // button: the text therefore ends 16dp from that edge (the
            // same inset as the field's text start in Penpot) without
            // the button looking lopsided.
            suffixIconConstraints: const BoxConstraints(
              minHeight: AppSpacing.controlHeight,
            ),
            suffixIcon: TextButton(
              onPressed: widget.enabled
                  ? () => setState(() => _visible = !_visible)
                  : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.controlHeight),
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.lg,
                  end: AppSpacing.lg,
                ),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _visible ? l10n.passwordHide : l10n.passwordShow,
                style: context.appTextStyles.label.copyWith(
                  color: context.appColors.action,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Multiline description field: label above, 14/16 input padding, and a
/// `{count} / {max}` counter below at the start (4dp gaps throughout).
class AppDescriptionField extends StatelessWidget {
  const AppDescriptionField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.fieldKey,
    this.validator,
    this.enabled = true,
    this.maxLength = 500,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final Key? fieldKey;
  final String? Function(String?)? validator;
  final bool enabled;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: context.appTextStyles.label.copyWith(
            color: context.appColors.ink,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          key: fieldKey,
          controller: controller,
          validator: validator,
          enabled: enabled,
          minLines: 3,
          maxLines: 6,
          maxLength: maxLength,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          textCapitalization: TextCapitalization.sentences,
          style: context.appTextStyles.body.copyWith(
            color: context.appColors.ink,
          ),
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            constraints: const BoxConstraints(minHeight: 96),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              '${value.text.length} / $maxLength',
              style: context.appTextStyles.meta.copyWith(
                color: context.appColors.ink2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Inline validation message under a field or selector (meta, danger).
class FieldError extends StatelessWidget {
  const FieldError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: context.appTextStyles.meta.copyWith(
        color: context.appColors.danger,
      ),
    );
  }
}

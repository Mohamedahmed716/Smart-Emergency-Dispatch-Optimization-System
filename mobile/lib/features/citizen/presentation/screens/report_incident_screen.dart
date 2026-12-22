import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/my_incidents_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/report_incident_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/report_location_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_location_state.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_submit_state.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/report_location_section.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/report_success_view.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/severity_picker.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class ReportIncidentScreen extends ConsumerStatefulWidget {
  const ReportIncidentScreen({super.key});

  @override
  ConsumerState<ReportIncidentScreen> createState() =>
      _ReportIncidentScreenState();
}

class _ReportIncidentScreenState extends ConsumerState<ReportIncidentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  Severity? _severity;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  /// Re-checks permission or service after the user returns from settings.
  void _onResume() {
    final location = ref.read(reportLocationControllerProvider);
    if (location.isLoading) return;
    if (location.value is ReportLocationReady) return;
    unawaited(ref.read(reportLocationControllerProvider.notifier).refresh());
  }

  void _submit() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    final severity = _severity;
    final location = ref.read(reportLocationControllerProvider).value;
    if (severity == null || location is! ReportLocationReady) return;
    unawaited(
      ref
          .read(reportIncidentControllerProvider.notifier)
          .submit(
            location: location.fix.point,
            severity: severity,
            description: _descriptionController.text,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final location = ref.watch(reportLocationControllerProvider);
    final submitState = ref.watch(reportIncidentControllerProvider);
    final isSending = submitState is ReportSubmitSending;
    final isVerifying = submitState is ReportSubmitVerifying;
    final isBusy = isSending || isVerifying;
    final isUnverified = submitState is ReportSubmitUnverified;
    final canSubmit =
        location.value is ReportLocationReady && !isBusy && !isUnverified;

    ref.listen(reportIncidentControllerProvider, (_, next) {
      final message = switch (next) {
        ReportSubmitFailed(:final failure) => failureMessage(failure, l10n),
        ReportSubmitNotReceived() => l10n.reportNotReceived,
        ReportSubmitUnverified() => l10n.reportUnverified,
        _ => null,
      };
      if (message == null) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    });

    return Scaffold(
      key: const Key('report-incident-screen'),
      appBar: AppBar(title: Text(l10n.reportIncidentTitle)),
      body: SafeArea(
        child: submitState is ReportSubmitted
            ? ReportSuccessView(
                incident: submitState.incident,
                onViewStatus: () {
                  ref.invalidate(myIncidentsProvider(null));
                  unawaited(
                    IncidentDetailRoute(id: submitState.incident.id)
                        .push<Object?>(context),
                  );
                },
                onDone: () {
                  ref.invalidate(myIncidentsProvider(null));
                  const CitizenHomeRoute().go(context);
                },
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ReportLocationSection(enabled: !isBusy),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        l10n.reportSeverityLabel,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FormField<Severity>(
                        validator: (value) =>
                            value == null ? l10n.reportSeverityRequired : null,
                        builder: (field) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SeverityPicker(
                              value: _severity,
                              enabled: !isBusy,
                              onChanged: (value) {
                                field.didChange(value);
                                setState(() => _severity = value);
                              },
                            ),
                            if (field.hasError)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.xs,
                                ),
                                child: Text(
                                  field.errorText!,
                                  key: const Key('report-severity-error'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      TextFormField(
                        key: const Key('report-description-field'),
                        controller: _descriptionController,
                        enabled: !isBusy,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 500,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: l10n.reportDescriptionLabel,
                          hintText: l10n.reportDescriptionHint,
                          border: const OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                        validator: (value) {
                          final text = value?.trim() ?? '';
                          if (text.isEmpty) {
                            return l10n.reportDescriptionRequired;
                          }
                          if (text.length > 500) {
                            return l10n.reportDescriptionTooLong;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (isVerifying) ...[
                        Text(
                          l10n.reportVerifying,
                          key: const Key('report-verifying'),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (isUnverified) ...[
                        Text(
                          l10n.reportUnverified,
                          key: const Key('report-unverified'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: AppSpacing.touchTarget,
                          child: OutlinedButton(
                            key: const Key('report-check-again'),
                            onPressed: () => unawaited(
                              ref
                                  .read(
                                    reportIncidentControllerProvider.notifier,
                                  )
                                  .checkAgain(),
                            ),
                            child: Text(l10n.reportCheckAgainAction),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      SizedBox(
                        height: AppSpacing.touchTarget,
                        child: FilledButton(
                          key: const Key('report-submit'),
                          onPressed: canSubmit ? _submit : null,
                          child: isSending
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(l10n.reportSubmit),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

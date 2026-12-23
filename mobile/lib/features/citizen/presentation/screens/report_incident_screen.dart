import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/domain/geo_point.dart';
import 'package:smart_dispatch_mobile/core/domain/severity.dart';
import 'package:smart_dispatch_mobile/core/error/failure.dart';
import 'package:smart_dispatch_mobile/core/error/failure_messages.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_banner.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_button.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_text_field.dart';
import 'package:smart_dispatch_mobile/core/widgets/severity_selector.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/my_incidents_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/report_incident_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/providers/report_location_controller.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_location_state.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/report_submit_state.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/routes/citizen_routes.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/report_location_section.dart';
import 'package:smart_dispatch_mobile/features/citizen/presentation/widgets/report_success_view.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

class ReportIncidentScreen extends ConsumerStatefulWidget {
  const ReportIncidentScreen({super.key});

  @override
  ConsumerState<ReportIncidentScreen> createState() =>
      _ReportIncidentScreenState();
}

class _ReportIncidentScreenState extends ConsumerState<ReportIncidentScreen> {
  final _descriptionController = TextEditingController();
  Severity? _severity;
  GeoPoint? _pinPoint;
  GeoPoint? _lastFixPoint;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(onResume: _onResume);
    _descriptionController.addListener(_onDescriptionChanged);
  }

  @override
  void dispose() {
    _descriptionController.removeListener(_onDescriptionChanged);
    _lifecycleListener.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _onDescriptionChanged() {
    if (mounted) setState(() {});
  }

  /// Re-checks permission or service after the user returns from settings.
  void _onResume() {
    final location = ref.read(reportLocationControllerProvider);
    if (location.isLoading) return;
    if (location.value is ReportLocationReady) return;
    unawaited(ref.read(reportLocationControllerProvider.notifier).refresh());
  }

  void _submit() {
    final severity = _severity;
    final location = ref.read(reportLocationControllerProvider).value;
    final description = _descriptionController.text.trim();
    if (severity == null ||
        description.isEmpty ||
        description.length > 500 ||
        location is! ReportLocationReady) {
      return;
    }
    unawaited(
      ref
          .read(reportIncidentControllerProvider.notifier)
          .submit(
            location: _pinPoint ?? location.fix.point,
            severity: severity,
            description: _descriptionController.text,
          ),
    );
  }

  Future<void> _openSettings(Future<bool> Function() open) async {
    try {
      await open();
    } on Failure catch (failure) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(failure, l10n))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final location = ref.watch(reportLocationControllerProvider);
    final locationValue = location.value;
    if (locationValue is ReportLocationReady &&
        locationValue.fix.point != _lastFixPoint) {
      _lastFixPoint = locationValue.fix.point;
      _pinPoint = locationValue.fix.point;
    }
    final submitState = ref.watch(reportIncidentControllerProvider);
    final isSending = submitState is ReportSubmitSending;
    final isVerifying = submitState is ReportSubmitVerifying;
    final isBusy = isSending || isVerifying;
    final isUnverified = submitState is ReportSubmitUnverified;
    final hasValidForm =
        _severity != null &&
        _descriptionController.text.trim().isNotEmpty &&
        _descriptionController.text.trim().length <= 500;
    final canSubmit =
        locationValue is ReportLocationReady &&
        hasValidForm &&
        !isBusy &&
        !isUnverified;
    final isReady = locationValue is ReportLocationReady;
    final locationNotifier = ref.read(
      reportLocationControllerProvider.notifier,
    );
    // While location is missing, the docked primary button carries the
    // location action (Penpot `Location needed` boards); the form
    // sections appear once a fix is ready.
    final (
      locationActionLabel,
      locationActionKey,
      onLocationAction,
    ) = switch (locationValue) {
      ReportLocationPermissionDenied() => (
        l10n.reportLocationAllowAction,
        const Key('report-location-allow'),
        () => unawaited(locationNotifier.requestPermission()),
      ),
      ReportLocationPermanentlyDenied() => (
        l10n.reportLocationOpenSettings,
        const Key('report-location-open-settings'),
        () => unawaited(_openSettings(locationNotifier.openAppSettings)),
      ),
      ReportLocationServiceDisabled() => (
        l10n.reportLocationTurnOnAction,
        const Key('report-location-open-location-settings'),
        () => unawaited(_openSettings(locationNotifier.openLocationSettings)),
      ),
      _ => (null, null, null),
    };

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
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ReportLocationSection(
                            enabled: !isBusy,
                            pinPoint: _pinPoint,
                            onPinMoved: (point) =>
                                setState(() => _pinPoint = point),
                          ),
                          if (isReady) ...[
                            const SizedBox(height: AppSpacing.xl),
                            Text(
                              l10n.reportSeverityQuestion,
                              style: styles.label.copyWith(color: colors.ink),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            SeveritySelector(
                              value: _severity,
                              enabled: !isBusy,
                              onChanged: (value) =>
                                  setState(() => _severity = value),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            AppDescriptionField(
                              fieldKey: const Key('report-description-field'),
                              label: l10n.reportDescriptionQuestion,
                              hint: l10n.reportDescriptionExampleHint,
                              controller: _descriptionController,
                              enabled: !isBusy,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  _DockedSendBar(
                    submitState: submitState,
                    isSending: isSending,
                    isVerifying: isVerifying,
                    isUnverified: isUnverified,
                    canSubmit: canSubmit,
                    locationActionLabel: locationActionLabel,
                    locationActionKey: locationActionKey,
                    onLocationAction: onLocationAction,
                    showReadyHint:
                        locationValue is ReportLocationReady &&
                        !hasValidForm &&
                        !isBusy &&
                        !isUnverified,
                    onSubmit: _submit,
                    onCheckAgain: () => unawaited(
                      ref
                          .read(reportIncidentControllerProvider.notifier)
                          .checkAgain(),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _DockedSendBar extends StatelessWidget {
  const _DockedSendBar({
    required this.submitState,
    required this.isSending,
    required this.isVerifying,
    required this.isUnverified,
    required this.canSubmit,
    required this.showReadyHint,
    required this.onSubmit,
    required this.onCheckAgain,
    this.locationActionLabel,
    this.locationActionKey,
    this.onLocationAction,
  });

  final ReportSubmitState submitState;
  final bool isSending;
  final bool isVerifying;
  final bool isUnverified;
  final bool canSubmit;
  final bool showReadyHint;
  final VoidCallback onSubmit;
  final VoidCallback onCheckAgain;

  /// When location is missing, the docked button is the location
  /// action instead of Send (Penpot `Location needed` boards).
  final String? locationActionLabel;
  final Key? locationActionKey;
  final VoidCallback? onLocationAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final styles = context.appTextStyles;
    final hasSendFailure =
        submitState is ReportSubmitFailed ||
        submitState is ReportSubmitNotReceived;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasSendFailure) ...[
            AppBanner(
              key: const Key('report-send-failed-banner'),
              variant: AppBannerVariant.sendFailed,
              message: l10n.reportSendFailedBanner,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (isVerifying) ...[
            Text(
              l10n.reportVerifying,
              key: const Key('report-verifying'),
              style: styles.meta.copyWith(color: colors.ink2),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (isUnverified) ...[
            AppBanner(
              key: const Key('report-unverified'),
              variant: AppBannerVariant.sendFailed,
              message: l10n.reportUnverified,
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              key: const Key('report-check-again'),
              label: l10n.reportCheckAgainAction,
              variant: AppButtonVariant.secondary,
              onPressed: onCheckAgain,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (locationActionLabel != null)
            AppButton(
              key: locationActionKey,
              label: locationActionLabel!,
              onPressed: onLocationAction,
            )
          else
            AppButton(
              key: const Key('report-submit'),
              label: isSending ? l10n.reportSending : l10n.reportSubmit,
              loading: isSending,
              onPressed: canSubmit ? onSubmit : null,
            ),
          if (showReadyHint && locationActionLabel == null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              l10n.reportReadyHint,
              key: const Key('report-ready-hint'),
              style: styles.meta.copyWith(color: colors.ink2),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

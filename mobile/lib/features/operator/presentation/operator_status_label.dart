import 'package:smart_dispatch_mobile/features/operator/domain/entities/operator_status.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

String operatorStatusLabel(OperatorStatus status, AppLocalizations l10n) =>
    switch (status) {
      OperatorStatus.offDuty => l10n.operatorDutyStatusOffDuty,
      OperatorStatus.available => l10n.operatorDutyStatusAvailable,
      OperatorStatus.onMission => l10n.operatorDutyStatusOnMission,
    };

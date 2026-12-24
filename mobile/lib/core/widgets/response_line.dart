import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/theme/app_colors.dart';
import 'package:smart_dispatch_mobile/core/theme/app_radii.dart';
import 'package:smart_dispatch_mobile/core/theme/app_spacing.dart';
import 'package:smart_dispatch_mobile/core/theme/app_typography.dart';
import 'package:smart_dispatch_mobile/generated/l10n/app_localizations.dart';

/// Reported → Assigned → Arrived → Resolved progress line: four equal
/// stages, each a 4-high top bar (action when reached, line otherwise),
/// the stage label under it (ink when reached, ink2 otherwise) and the
/// time or `--:--` below in ink2. 4dp gaps throughout.
class ResponseLine extends StatelessWidget {
  const ResponseLine({
    super.key,
    required this.reportedAt,
    this.assignedAt,
    this.arrivedAt,
    this.resolvedAt,
  });

  final DateTime? reportedAt;
  final DateTime? assignedAt;
  final DateTime? arrivedAt;
  final DateTime? resolvedAt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final times = <DateTime?>[reportedAt, assignedAt, arrivedAt, resolvedAt];
    final labels = <String>[
      l10n.incidentDetailCreatedLabel,
      l10n.incidentDetailAssignedAtLabel,
      l10n.incidentDetailArrivedAtLabel,
      l10n.incidentDetailResolvedAtLabel,
    ];
    final format = DateFormat.Hm(l10n.localeName);
    return Semantics(
      label: [
        for (var i = 0; i < 4; i++)
          '${labels[i]} ${times[i] == null ? '--:--' : format.format(times[i]!)}',
      ].join(', '),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: times[i] != null ? colors.action : colors.line,
                      borderRadius: BorderRadius.circular(AppRadii.bar),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    labels[i],
                    style: context.appTextStyles.meta.copyWith(
                      color: times[i] != null ? colors.ink : colors.ink2,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    times[i] == null ? '--:--' : format.format(times[i]!),
                    style: context.appTextStyles.meta.copyWith(
                      color: colors.ink2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

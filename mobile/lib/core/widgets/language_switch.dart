import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_segmented_control.dart';

/// English/العربية switch (176 wide) in the segmented-control style.
/// The labels are language endonyms, shown as-is in both locales.
/// Reports the chosen [Locale]; persistence is the caller's job.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({
    super.key,
    required this.locale,
    required this.onChanged,
  });

  final Locale locale;
  final ValueChanged<Locale> onChanged;

  static const Locale english = Locale('en');
  static const Locale arabic = Locale('ar');

  @override
  Widget build(BuildContext context) {
    final selected = locale.languageCode == arabic.languageCode
        ? arabic
        : english;
    return SizedBox(
      width: 176,
      child: AppSegmentedControl<Locale>(
        options: const [
          SegmentOption(value: english, label: 'English'),
          SegmentOption(value: arabic, label: 'العربية'),
        ],
        selected: selected,
        onChanged: onChanged,
      ),
    );
  }
}

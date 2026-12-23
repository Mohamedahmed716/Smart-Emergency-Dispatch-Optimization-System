import 'package:material_ui/material_ui.dart';
import 'package:smart_dispatch_mobile/core/widgets/app_segmented_control.dart';

/// The All/Open/Resolved filter, as a design-system segmented control.
class FilterControl<T> extends StatelessWidget {
  const FilterControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<SegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppSegmentedControl<T>(
      options: options,
      selected: selected,
      onChanged: onChanged,
    );
  }
}

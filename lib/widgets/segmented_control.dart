import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_elevation.dart';
import 'package:pos_flutter/theme/app_motion.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// One option in a [SegmentedControl]: the value it stands for and the
/// text shown.
class Segment<T> {
  final T value;
  final String label;

  const Segment({required this.value, required this.label});
}

/// A row of options where exactly one is selected: Cash / GCash,
/// Senior Citizen / PWD. The selected option is a white "card" on a grey
/// track.
///
/// ```dart
/// SegmentedControl<PaymentMethod>(
///   segments: const [
///     Segment(value: PaymentMethod.cash, label: 'Cash'),
///     Segment(value: PaymentMethod.gcash, label: 'GCash'),
///   ],
///   selected: _method,
///   onChanged: (method) => setState(() => _method = method),
/// )
/// ```
///
/// Dart note: `<T>` is a "type parameter". It lets the same widget work
/// with any kind of value (an enum, a String...) while Dart still checks
/// that `selected` and `onChanged` use the same kind as the segments.
/// You fill it in when you use the widget: `SegmentedControl<PaymentMethod>`.
class SegmentedControl<T> extends StatelessWidget {
  final List<Segment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Total height. 52 for the big Cash/GCash switch, 44 for smaller ones.
  final double height;

  const SegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.height = AppSizes.buttonSmall,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(AppSpacing.s4),
      decoration: BoxDecoration(
        color: AppColors.tile,
        borderRadius: AppRadius.button,
      ),
      child: Row(
        children: [
          for (final segment in segments)
            Expanded(child: _buildSegment(segment, segment.value == selected)),
        ],
      ),
    );
  }

  Widget _buildSegment(Segment<T> segment, bool isSelected) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(segment.value),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? AppColors.surface : Colors.transparent,
            borderRadius: AppRadius.input,
            boxShadow: isSelected ? AppElevation.raised : AppElevation.none,
          ),
          child: Text(
            segment.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.item.copyWith(
              color: isSelected ? AppColors.ink : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }
}

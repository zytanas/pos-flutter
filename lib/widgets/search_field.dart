import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// Grey search box with a magnifier icon ("Search menu").
///
/// Calls [onChanged] on every keystroke. While there is text, an × button
/// appears that clears it (and calls [onChanged] with '').
///
/// Flutter note: this is a StatefulWidget because it needs to remember
/// something between rebuilds: its controller, if the parent didn't pass
/// one. `State` is where that memory lives (like `data()` in Vue).
class SearchField extends StatefulWidget {
  final ValueChanged<String> onChanged;
  final String hintText;

  /// Optional: pass one if the screen needs to read or reset the text.
  final TextEditingController? controller;

  const SearchField({
    super.key,
    required this.onChanged,
    this.hintText = 'Search menu',
    this.controller,
  });

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  /// Created here only when the parent didn't pass a controller.
  TextEditingController? _ownController;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());
  // Dart note: `??` is like JS `??`. `??=` assigns only if the left side is
  // null, so the controller is created once, the first time it's needed.

  @override
  void dispose() {
    _ownController?.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged('');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final noBorder = OutlineInputBorder(
      borderRadius: AppRadius.button,
      borderSide: BorderSide.none,
    );

    return SizedBox(
      height: AppSizes.buttonSmall,
      child: TextField(
        controller: _controller,
        onChanged: (text) {
          widget.onChanged(text);
          setState(() {}); // show or hide the × button
        },
        textInputAction: TextInputAction.search,
        style: AppTextStyles.input,
        textAlignVertical: TextAlignVertical.center,
        decoration: InputDecoration(
          hintText: widget.hintText,
          filled: true,
          fillColor: AppColors.tile,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
          ),
          prefixIcon: const Icon(
            Icons.search,
            size: AppSizes.icon,
            color: AppColors.muted,
          ),
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
                  onPressed: _clear,
                  tooltip: 'Clear search',
                  icon: const Icon(
                    Icons.close,
                    size: AppSizes.icon,
                    color: AppColors.muted,
                  ),
                ),
          border: noBorder,
          enabledBorder: noBorder,
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.button,
            borderSide: const BorderSide(color: AppColors.borderStrong),
          ),
        ),
      ),
    );
  }
}

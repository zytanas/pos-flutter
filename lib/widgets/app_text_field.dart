import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// A labelled text input: the label sits above a white, outlined field.
///
/// ```dart
/// AppTextField(
///   label: 'Customer name',
///   controller: _nameController,
///   textCapitalization: TextCapitalization.words,
/// )
/// ```
///
/// Flutter note: a `TextEditingController` holds the field's text (like a
/// `ref` bound with `v-model` in Vue). The screen that owns the controller
/// reads `controller.text` and must call `controller.dispose()` when done.
class AppTextField extends StatelessWidget {
  /// Shown above the field. Optional.
  final String? label;

  final TextEditingController? controller;
  final String? hintText;

  /// Red message under the field; null means no error.
  final String? errorText;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final bool autofocus;

  /// Right-aligns the text (useful for prices).
  final TextAlign textAlign;

  /// Fixed text before what is typed, e.g. '₱' in a price field.
  final String? prefixText;

  /// What screen readers say for a field with no visible [label], e.g.
  /// "Price of Large".
  final String? semanticLabel;

  const AppTextField({
    super.key,
    this.label,
    this.controller,
    this.hintText,
    this.errorText,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.enabled = true,
    this.autofocus = false,
    this.textAlign = TextAlign.start,
    this.prefixText,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      enabled: enabled,
      autofocus: autofocus,
      textAlign: textAlign,
      style: AppTextStyles.input,
      decoration: InputDecoration(
        hintText: hintText,
        prefixText: prefixText,
        prefixStyle: AppTextStyles.input.copyWith(color: AppColors.muted),
        errorText: errorText,
        errorStyle: AppTextStyles.caption.copyWith(color: AppColors.danger),
        // The rest (white fill, borders, radius) comes from the
        // inputDecorationTheme in app_theme.dart.
        constraints: const BoxConstraints(minHeight: AppSizes.input),
        disabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.input,
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    );

    // Dart note: `label` is a nullable field, so Dart can't be sure it stays
    // non-null between the check and the use. Copying it into a local
    // variable lets the `if` "promote" it to a plain String.
    final label = this.label;
    if (label == null) {
      final semanticLabel = this.semanticLabel;
      if (semanticLabel == null) return field;
      return Semantics(label: semanticLabel, child: field);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.s8),
        field,
      ],
    );
  }
}

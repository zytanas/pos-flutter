import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';
import 'package:pos_flutter/theme/app_radius.dart';
import 'package:pos_flutter/theme/app_spacing.dart';
import 'package:pos_flutter/theme/app_text_styles.dart';

/// Builds the app-wide Material theme from our tokens.
/// Widgets that don't set their own style (dialogs, snack bars, plain
/// Material buttons) pick these defaults up automatically, a bit like
/// global CSS. Our own components in lib/widgets/ style themselves.
ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.ink,
    primary: AppColors.ink,
    onPrimary: AppColors.onInk,
    secondary: AppColors.accent,
    onSecondary: AppColors.ink,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    error: AppColors.danger,
    outline: AppColors.borderStrong,
    outlineVariant: AppColors.border,
  );

  final buttonShape = RoundedRectangleBorder(borderRadius: AppRadius.button);
  const minButtonSize = Size(AppSizes.buttonSmall, AppSizes.buttonSmall);

  return ThemeData(
    colorScheme: colorScheme,
    // Every Text uses Inter unless a style says otherwise.
    fontFamily: AppTextStyles.fontFamily,
    scaffoldBackgroundColor: AppColors.background,
    dividerColor: AppColors.border,
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: AppSizes.borderWidth,
      space: AppSizes.borderWidth,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      barrierColor: AppColors.scrim,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.dialog),
      titleTextStyle: AppTextStyles.title,
      contentTextStyle: AppTextStyles.body,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minButtonSize,
        shape: buttonShape,
        textStyle: AppTextStyles.item,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minButtonSize,
        shape: buttonShape,
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.borderStrong),
        textStyle: AppTextStyles.item,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: minButtonSize,
        shape: buttonShape,
        foregroundColor: AppColors.ink,
        textStyle: AppTextStyles.item,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: AppTextStyles.input.copyWith(color: AppColors.muted),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s12,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadius.input,
        borderSide: const BorderSide(color: AppColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadius.input,
        borderSide: const BorderSide(color: AppColors.ink, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppRadius.input,
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppRadius.input,
        borderSide: const BorderSide(color: AppColors.danger, width: 2),
      ),
      border: OutlineInputBorder(borderRadius: AppRadius.input),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.ink,
      selectionColor: AppColors.accentSoft,
      selectionHandleColor: AppColors.ink,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      // A card centred at the bottom instead of a full-width bar, so it
      // doesn't cover the buttons at the bottom of side panels (Save in
      // Menu management, Charge in the cart).
      width: AppSizes.snackBarWidth,
      backgroundColor: AppColors.ink,
      contentTextStyle: AppTextStyles.item.copyWith(color: AppColors.onInk),
      shape: RoundedRectangleBorder(borderRadius: AppRadius.card),
    ),
  );
}

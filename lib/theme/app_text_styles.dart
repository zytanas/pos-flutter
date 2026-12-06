import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/theme/app_colors.dart';

/// Text styles. Sizes are large on purpose: cashiers read the screen at
/// arm's length.
class AppTextStyles {
  AppTextStyles._();

  static const TextStyle categoryTab = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle tileName = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.2,
  );

  static const TextStyle tilePrice = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.primary,
  );

  static const TextStyle panelTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const TextStyle cartItemName = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static const TextStyle cartItemDetail = TextStyle(
    fontSize: 15,
    color: AppColors.textSecondary,
  );

  static const TextStyle quantity = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 16,
    color: AppColors.textSecondary,
  );

  static const TextStyle subtotal = TextStyle(
    fontSize: 18,
    color: AppColors.textSecondary,
  );

  static const TextStyle total = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
  );

  static const TextStyle chargeButton = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w800,
  );
}

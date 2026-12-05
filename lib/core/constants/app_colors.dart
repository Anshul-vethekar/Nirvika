import 'package:flutter/material.dart';

/// Central colour palette for NIRVIKA. Colours are defined once here and consumed
/// through [ThemeData] / [ColorScheme] so light and dark themes stay consistent.
abstract final class AppColors {
  const AppColors._();

  // Brand
  static const Color navy = Color(0xFF0B1F3A);
  static const Color violet = Color(0xFF6C4CF1);
  static const Color red = Color(0xFFD32F2F);
  static const Color green = Color(0xFF2E7D32);
  static const Color amber = Color(0xFFF9A825);
  static const Color greyText = Color(0xFF64748B);

  // Neutrals
  static const Color lightBackground = Color(0xFFF5F6FA);
  static const Color darkBackground = Color(0xFF0E1117);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color darkSurface = Color(0xFF161B24);

  // Tones
  static const Color navyTint = Color(0xFF1B3563);
  static const Color violetTint = Color(0xFF8A74F5);
  static const Color redTint = Color(0xFFEF5350);
  static const Color greenTint = Color(0xFF66BB6A);
}

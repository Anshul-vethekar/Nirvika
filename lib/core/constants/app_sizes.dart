/// Shared spacing, radius and sizing tokens. Keeping these in one place keeps the
/// 16px gutter/gap rhythm consistent across every screen.
abstract final class AppSizes {
  const AppSizes._();

  static const double gutter = 16;
  static const double gapXs = 4;
  static const double gapSm = 8;
  static const double gapMd = 12;
  static const double gapLg = 16;
  static const double gapXl = 24;
  static const double gapXxl = 32;

  static const double radiusSm = 10;
  static const double radiusMd = 16;
  static const double radiusLg = 24;
  static const double radiusPill = 999;

  static const double buttonHeight = 52;
  static const double sosButtonSize = 200;

  static const double iconSm = 18;
  static const double iconMd = 24;
  static const double iconLg = 32;
}

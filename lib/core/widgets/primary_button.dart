import 'package:flutter/material.dart';

import '../constants/app_sizes.dart';

/// Full-width primary action button with an inline loading state.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.color,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final Color? color;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? const SizedBox(
            height: AppSizes.iconSm,
            width: AppSizes.iconSm,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: AppSizes.iconSm),
                const SizedBox(width: AppSizes.gapSm),
              ],
              Text(label),
            ],
          );

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: (color != null || foregroundColor != null)
            ? ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: foregroundColor,
              )
            : null,
        child: child,
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_sizes.dart';
import 'primary_button.dart';

/// Circular countdown used by the SOS flow. Purely presentational — the caller owns
/// the timer and drives [remainingSeconds].
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.totalSeconds,
    required this.remainingSeconds,
    required this.onCancel,
    this.title = 'Sending emergency alert',
    this.subtitle = 'Tap cancel if this was accidental',
  });

  final int totalSeconds;
  final int remainingSeconds;
  final VoidCallback onCancel;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = totalSeconds == 0 ? 0.0 : remainingSeconds / totalSeconds;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSizes.gapXl),
        SizedBox(
          height: AppSizes.sosButtonSize,
          width: AppSizes.sosButtonSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size.square(AppSizes.sosButtonSize),
                painter: _RingPainter(
                  progress: progress.clamp(0.0, 1.0),
                  color: theme.colorScheme.error,
                  trackColor: theme.colorScheme.error.withValues(alpha: 0.15),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$remainingSeconds',
                    style: theme.textTheme.displayMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  Text('seconds', style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSizes.gapXl),
        Text(subtitle, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
        const SizedBox(height: AppSizes.gapXl),
        PrimaryButton(
          label: 'Cancel',
          icon: Icons.close,
          color: theme.colorScheme.surface,
          foregroundColor: theme.colorScheme.onSurface,
          onPressed: onCancel,
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color, required this.trackColor});

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - stroke) / 2;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

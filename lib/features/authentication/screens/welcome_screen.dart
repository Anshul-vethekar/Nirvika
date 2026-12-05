import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/primary_button.dart';

/// First screen for signed-out users: explains the value and offers sign in/create.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.gapXl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Container(
                height: 88,
                width: 88,
                decoration: BoxDecoration(
                  color: AppColors.violet.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                ),
                child: const Icon(Icons.shield_moon, size: 44, color: AppColors.violet),
              ),
              const SizedBox(height: AppSizes.gapXl),
              Text(
                'Your safety, intelligently protected',
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: AppSizes.gapMd),
              Text(
                'Risk-aware routing, one-tap SOS, trusted-contact alerts and a secure '
                'evidence vault — built to be honest about what it can and cannot do.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const Spacer(),
              PrimaryButton(
                label: AppStrings.login,
                onPressed: () => context.push(AppRoutes.login),
              ),
              const SizedBox(height: AppSizes.gapMd),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.register),
                child: const Text(AppStrings.register),
              ),
              const SizedBox(height: AppSizes.gapSm),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';

/// Password recovery. The backend exposes no self-service reset endpoint, so this
/// screen is honest about the current limitation instead of faking an email flow.
class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.gapXl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, color: theme.colorScheme.primary),
                        const SizedBox(width: AppSizes.gapSm),
                        Text('Self-service reset unavailable',
                            style: theme.textTheme.titleSmall),
                      ],
                    ),
                    const SizedBox(height: AppSizes.gapSm),
                    Text(
                      'This build of NIRVIKA does not include an automated password reset '
                      'flow. To regain access, contact support and verify your identity '
                      'with your registered mobile number.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              PrimaryButton(
                label: 'Back to sign in',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

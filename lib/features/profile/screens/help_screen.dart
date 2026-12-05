import 'package:flutter/material.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';

/// Help / FAQ. Every answer is scoped to what the app actually does.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: const [
            SectionHeader(
              title: 'How NIRVIKA keeps its promises',
              subtitle: 'What it can do, and what it cannot',
            ),
            _Faq(
              q: 'Does an SOS message get delivered instantly?',
              a: 'When you raise an alert the incident is sent to the NIRVIKA backend and '
                  'an SMS is dispatched from your phone. Each recipient’s delivery state '
                  'is shown separately (Queued, Submitted, Delivered, Failed, Unknown) — '
                  'a message is never marked delivered unless the network confirms it.',
            ),
            _Faq(
              q: 'Will it protect me if my phone is switched off?',
              a: 'No. Shake, voice and volume-key detection all require the phone to be '
                  'powered on with protection running. NIRVIKA never claims otherwise.',
            ),
            _Faq(
              q: 'What is the duress PIN?',
              a: 'A secondary PIN that raises a silent alert without showing the SOS '
                  'screen. It does not unlock your phone — it only triggers the alert.',
            ),
            _Faq(
              q: 'Why does the map show a placeholder?',
              a: AppStrings.mapsNotConfigured,
            ),
            _Faq(
              q: 'What does "Degraded" protection mean?',
              a: 'The background service is running but a needed capability is missing — '
                  'for example notifications are disabled. The card always states the '
                  'specific reason.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq({required this.q, required this.a});

  final String q;
  final String a;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(q, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSizes.gapSm),
            Text(a, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

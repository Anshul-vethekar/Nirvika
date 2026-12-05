import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';

/// Plain-language summary of how NIRVIKA handles data. Deliberately concrete and
/// bounded by what the app actually does — no marketing promises.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: const [
            SectionHeader(
              title: 'What is collected',
              subtitle: 'Only what an alert or a guarded journey needs',
            ),
            _PrivacyPoint(
              icon: Icons.location_on_outlined,
              title: 'Location',
              body:
                  'Your position is read when you raise an alert, during an active '
                  'emergency and while a Journey Guardian session is running. It is sent '
                  'to the NIRVIKA backend so contacts can be told where you are.',
            ),
            _PrivacyPoint(
              icon: Icons.mic_none,
              title: 'Audio and video evidence',
              body:
                  'Recording only happens if you enable it and the microphone/camera '
                  'permission is granted. Evidence is uploaded to your account and kept '
                  'until its retention date, after which it can be deleted.',
            ),
            _PrivacyPoint(
              icon: Icons.contacts_outlined,
              title: 'Emergency contacts',
              body:
                  'The names and numbers you add are stored so alerts can reach them. '
                  'They are shown only to you.',
            ),
            _PrivacyPoint(
              icon: Icons.cloud_off_outlined,
              title: 'Offline cache',
              body:
                  'Recent data (like your activity list) is cached on this device so it '
                  'can be shown when the network is unavailable. You can clear it from '
                  'Data management.',
            ),
            _PrivacyPoint(
              icon: Icons.dns_outlined,
              title: 'Backend',
              body: 'This build talks to: ${AppConfig.apiBaseUrl}',
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyPoint extends StatelessWidget {
  const _PrivacyPoint({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
      child: AppCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: AppSizes.gapMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSizes.gapXs),
                  Text(body, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../protection_mode/providers/protection_providers.dart';

/// Recording preferences (audio/video/SMS) stored alongside the protection options so
/// the SOS flow and the settings screen never disagree.
class RecordingPrefsScreen extends ConsumerWidget {
  const RecordingPrefsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final options = ref.watch(protectionOptionsProvider);
    final notifier = ref.read(protectionOptionsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Recording')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            const SectionHeader(
              title: 'Automatic capture',
              subtitle: 'What to record when an incident is raised',
            ),
            AppCard(
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Record audio'),
                    subtitle: const Text('Capture ambient audio as evidence.'),
                    value: options.recordAudio,
                    onChanged: (v) => notifier.update(options.copyWith(recordAudio: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Record video'),
                    subtitle: const Text('Capture video where the camera is available.'),
                    value: options.recordVideo,
                    onChanged: (v) => notifier.update(options.copyWith(recordVideo: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Text contacts automatically'),
                    subtitle: const Text('Send the alert SMS to your trusted contacts.'),
                    value: options.smsToContacts,
                    onChanged: (v) => notifier.update(options.copyWith(smsToContacts: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            AppCard(
              child: Text(
                'Recording starts only when the platform grants the microphone or camera '
                'permission. If it cannot start, the incident is still raised and the '
                'recording is reported as NONE or FAILED — never as if it worked.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

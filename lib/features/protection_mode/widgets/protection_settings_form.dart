import 'package:flutter/material.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/protection.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';

/// Presentational editor for [ProtectionOptions]. Used by both the onboarding wizard
/// and the protection settings screen so the controls never drift apart.
class ProtectionSettingsForm extends StatefulWidget {
  const ProtectionSettingsForm({
    super.key,
    required this.options,
    required this.onChanged,
    this.showVoicePhrase = true,
  });

  final ProtectionOptions options;
  final ValueChanged<ProtectionOptions> onChanged;
  final bool showVoicePhrase;

  static const List<int> countdownChoices = [0, 3, 5, 10];

  @override
  State<ProtectionSettingsForm> createState() => _ProtectionSettingsFormState();
}

class _ProtectionSettingsFormState extends State<ProtectionSettingsForm> {
  late final TextEditingController _voiceController =
      TextEditingController(text: widget.options.voicePhrase);

  @override
  void dispose() {
    _voiceController.dispose();
    super.dispose();
  }

  ProtectionOptions get _options => widget.options;

  void _update(ProtectionOptions options) => widget.onChanged(options);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'SOS trigger',
          subtitle: 'How NIRVIKA reacts when you need help',
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Countdown before alert', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSizes.gapSm),
              Wrap(
                spacing: AppSizes.gapSm,
                children: [
                  for (final seconds in ProtectionSettingsForm.countdownChoices)
                    ChoiceChip(
                      label: Text(seconds == 0 ? 'Instant' : '${seconds}s'),
                      selected: _options.countdownSeconds == seconds,
                      onSelected: (_) =>
                          _update(_options.copyWith(countdownSeconds: seconds)),
                    ),
                ],
              ),
              const Divider(height: AppSizes.gapXl),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Silent SOS'),
                subtitle: const Text('No siren, screen flashes or sounds.'),
                value: _options.silent,
                onChanged: (v) => _update(_options.copyWith(silent: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Volume-button trigger'),
                subtitle: const Text('Pressing the volume key opens a silent countdown.'),
                value: _options.volumeButtonEnabled,
                onChanged: (v) => _update(_options.copyWith(volumeButtonEnabled: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fall detection'),
                subtitle: const Text('A suspected fall asks for confirmation first.'),
                value: _options.fallDetectionEnabled,
                onChanged: (v) => _update(_options.copyWith(fallDetectionEnabled: v)),
              ),
              const Divider(height: AppSizes.gapXl),
              Row(
                children: [
                  Expanded(
                    child: Text('Shake sensitivity', style: theme.textTheme.titleSmall),
                  ),
                  Text('${(_options.shakeSensitivity * 100).round()}%'),
                ],
              ),
              Slider(
                value: _options.shakeSensitivity,
                min: 0,
                max: 1,
                divisions: 10,
                label: '${(_options.shakeSensitivity * 100).round()}%',
                onChanged: (v) => _update(_options.copyWith(shakeSensitivity: v)),
              ),
            ],
          ),
        ),
        if (widget.showVoicePhrase) ...[
          const SizedBox(height: AppSizes.gapLg),
          const SectionHeader(
            title: 'Voice trigger',
            subtitle: 'Say this phrase to raise an alert',
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _voiceController,
                  decoration: const InputDecoration(
                    labelText: 'Trigger phrase',
                    hintText: 'e.g. help me nirvika',
                    prefixIcon: Icon(Icons.record_voice_over_outlined),
                  ),
                  onChanged: (v) => _update(_options.copyWith(voicePhrase: v)),
                ),
                const SizedBox(height: AppSizes.gapSm),
                Text(
                  'Voice detection runs only while protection is active and the app can '
                  'access the microphone. It cannot trigger while the phone is powered off.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

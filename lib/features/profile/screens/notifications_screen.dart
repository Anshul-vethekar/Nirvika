import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';

/// Notification controls. Reports the real OS state (never assumes it is enabled) and
/// lets the user request the runtime permission or open system settings.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  static const String _stoppedKey = 'notify_on_protection_stop';

  bool? _enabled;
  bool _notifyOnStop = true;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    _notifyOnStop = prefs.getBool(_stoppedKey) ?? true;
    _refresh();
  }

  Future<void> _refresh() async {
    final enabled = await ref.read(notificationServiceProvider).areEnabled();
    if (mounted) setState(() => _enabled = enabled);
  }

  Future<void> _request() async {
    await ref.read(notificationServiceProvider).requestPermission();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = _enabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            const SectionHeader(
              title: 'System notifications',
              subtitle: 'Required so alerts and warnings can reach you',
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Notification permission',
                            style: theme.textTheme.titleSmall),
                      ),
                      StatusPill(
                        label: enabled == null
                            ? 'Checking…'
                            : (enabled ? 'Enabled' : 'Disabled'),
                        tone: enabled == true ? PillTone.success : PillTone.warning,
                        dense: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSizes.gapSm),
                  Text(
                    enabled == false
                        ? 'Notifications are turned off. Emergency warnings may not be '
                            'shown until you enable them.'
                        : 'Notifications are delivered through the system channel '
                            '"Emergency alerts".',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (enabled == false) ...[
                    const SizedBox(height: AppSizes.gapSm),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: _request,
                          icon: const Icon(Icons.notifications_active_outlined, size: 18),
                          label: const Text('Request'),
                        ),
                        TextButton.icon(
                          onPressed: openAppSettings,
                          icon: const Icon(Icons.settings_outlined, size: 18),
                          label: const Text('Open settings'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const SectionHeader(title: 'Preferences'),
            AppCard(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Warn me when protection stops'),
                subtitle: const Text(
                    'A notification when the background protection service is not running.'),
                value: _notifyOnStop,
                onChanged: (v) {
                  setState(() => _notifyOnStop = v);
                  ref.read(sharedPreferencesProvider).setBool(_stoppedKey, v);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

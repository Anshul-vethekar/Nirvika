import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../protection_mode/providers/protection_providers.dart';

/// Honest protection indicator. Shows green ONLY when the native layer reports the
/// service running with notifications enabled. Anything else is degraded/not protected
/// with the specific reason spelled out.
class ProtectionStatusCard extends ConsumerWidget {
  const ProtectionStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status = ref.watch(protectionStatusProvider);

    final PillTone tone;
    final IconData icon;
    if (status.isProtected) {
      tone = PillTone.success;
      icon = Icons.verified_user;
    } else if (status.isDegraded) {
      tone = PillTone.warning;
      icon = Icons.warning_amber;
    } else {
      tone = PillTone.danger;
      icon = Icons.gpp_bad;
    }

    return AppCard(
      borderColor: tone == PillTone.success ? null : theme.colorScheme.error.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _color(tone), size: AppSizes.iconMd),
              const SizedBox(width: AppSizes.gapSm),
              Expanded(
                child: Text(
                  status.platformAvailable ? status.label : 'Protection unavailable',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              StatusPill(label: status.label, tone: tone, dense: true),
            ],
          ),
          const SizedBox(height: AppSizes.gapSm),
          Text(status.statusReason, style: theme.textTheme.bodySmall),
          if (status.platformAvailable && status.running) ...[
            const SizedBox(height: AppSizes.gapMd),
            Wrap(
              spacing: AppSizes.gapSm,
              runSpacing: AppSizes.gapSm,
              children: [
                _CapabilityChip(label: 'Sensors', active: status.sensorsActive),
                _CapabilityChip(label: 'Microphone', active: status.microphoneActive),
                _CapabilityChip(label: 'Volume key', active: status.volumeKeyActive),
                _CapabilityChip(label: 'Notifications', active: status.notificationsEnabled),
              ],
            ),
          ],
          const SizedBox(height: AppSizes.gapSm),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => context.push(AppRoutes.protection),
              icon: const Icon(Icons.tune, size: 18),
              label: const Text('Protection settings'),
            ),
          ),
        ],
      ),
    );
  }

  static Color _color(PillTone tone) {
    switch (tone) {
      case PillTone.success:
        return const Color(0xFF2E7D32);
      case PillTone.warning:
        return const Color(0xFFF9A825);
      case PillTone.danger:
        return const Color(0xFFD32F2F);
      case PillTone.info:
        return const Color(0xFF6C4CF1);
      case PillTone.neutral:
        return const Color(0xFF64748B);
    }
  }
}

class _CapabilityChip extends StatelessWidget {
  const _CapabilityChip({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return StatusPill(
      label: label,
      tone: active ? PillTone.success : PillTone.neutral,
      icon: active ? Icons.check : Icons.remove,
      dense: true,
    );
  }
}

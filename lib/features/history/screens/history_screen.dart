import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/emergency.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../journey_guardian/providers/journey_providers.dart';
import '../../journey_guardian/screens/journey_list_screen.dart';
import '../providers/history_providers.dart';

/// Unified activity history: past emergency incidents and guarded journeys.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incidents = ref.watch(emergencyHistoryProvider);
    final journeys = ref.watch(journeyHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(emergencyHistoryProvider);
            ref.invalidate(journeyHistoryProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSizes.gutter),
            children: [
              const SectionHeader(
                title: 'Emergencies',
                subtitle: 'Incidents you raised, and how they ended',
              ),
              incidents.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  message: '$e',
                  onRetry: () => ref.invalidate(emergencyHistoryProvider),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return const AppCard(
                      child: Text(
                        'No emergency history. Incidents you raise will be listed '
                        'here once they are closed.',
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final incident in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
                          child: _IncidentTile(incident: incident),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSizes.gapXl),
              const SectionHeader(
                title: 'Journeys',
                subtitle: 'Past Journey Guardian sessions',
              ),
              journeys.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  message: '$e',
                  onRetry: () => ref.invalidate(journeyHistoryProvider),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return const EmptyState(
                      icon: Icons.directions_walk,
                      title: 'No journeys yet',
                      message: 'Guarded journeys you complete will appear here.',
                    );
                  }
                  return Column(
                    children: [
                      for (final journey in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
                          child: JourneyTile(journey: journey),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSizes.gapXxl),
            ],
          ),
        ),
      ),
    );
  }
}

class _IncidentTile extends StatelessWidget {
  const _IncidentTile({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  incident.incidentCode.isEmpty ? incident.id : incident.incidentCode,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              StatusPill(
                label: incident.status,
                tone: _statusTone(incident.status),
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: AppSizes.gapXs),
          Text(
            'Trigger: ${incident.triggerType}'
            '${incident.silent ? ' • silent' : ''}',
            style: theme.textTheme.bodySmall,
          ),
          if (incident.activatedAt != null)
            Text('Raised: ${incident.activatedAt}', style: theme.textTheme.bodySmall),
          if (incident.resolvedAt != null)
            Text('Resolved: ${incident.resolvedAt}', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  static PillTone _statusTone(String status) {
    switch (status) {
      case 'RESOLVED':
        return PillTone.success;
      case 'CANCELLED':
      case 'FALSE_ALARM':
        return PillTone.neutral;
      case 'FAILED':
        return PillTone.danger;
      default:
        // Anything still open is treated as live, never as "fine".
        return PillTone.warning;
    }
  }
}

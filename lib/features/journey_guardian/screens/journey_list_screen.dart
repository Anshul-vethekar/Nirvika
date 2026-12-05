import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/journey.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../providers/journey_providers.dart';

/// Lists active and past Journey Guardian sessions.
class JourneyListScreen extends ConsumerWidget {
  const JourneyListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeJourneysProvider);
    final history = ref.watch(journeyHistoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Journey Guardian')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.journeyCreate),
        icon: const Icon(Icons.add),
        label: const Text('New journey'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(activeJourneysProvider);
            ref.invalidate(journeyHistoryProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(AppSizes.gutter),
            children: [
              const SectionHeader(
                title: 'Active',
                subtitle: 'Journeys being watched right now',
              ),
              active.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  message: '$e',
                  onRetry: () => ref.invalidate(activeJourneysProvider),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return AppCard(
                      child: Text('No active journey. Start one to share your route.',
                          style: Theme.of(context).textTheme.bodyMedium),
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
              const SizedBox(height: AppSizes.gapXl),
              const SectionHeader(title: 'History'),
              history.when(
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

class JourneyTile extends StatelessWidget {
  const JourneyTile({super.key, required this.journey});

  final Journey journey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final from = journey.originLabel ?? 'Origin';
    final to = journey.destinationLabel ?? 'Destination';
    return AppCard(
      onTap: () => context.push(AppRoutes.journeyActive, extra: journey.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('$from → $to', style: theme.textTheme.titleSmall),
              ),
              StatusPill(
                label: journey.status,
                tone: journey.isOpen ? PillTone.info : PillTone.neutral,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: AppSizes.gapXs),
          Text(
            journey.safetyScore != null
                ? 'Safety ${journey.safetyScore}/100 • check-in every '
                    '${journey.checkInIntervalMinutes} min'
                : 'Check-in every ${journey.checkInIntervalMinutes} min',
            style: theme.textTheme.bodySmall,
          ),
          if (journey.nextCheckInAt != null)
            Text('Next check-in: ${journey.nextCheckInAt}',
                style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

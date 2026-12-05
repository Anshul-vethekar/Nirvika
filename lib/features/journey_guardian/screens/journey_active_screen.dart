import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/journey.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../providers/journey_providers.dart';

/// Live view of a Journey Guardian session: check in, mark arrival or cancel.
class JourneyActiveScreen extends ConsumerStatefulWidget {
  const JourneyActiveScreen({super.key, this.journeyId});

  final String? journeyId;

  @override
  ConsumerState<JourneyActiveScreen> createState() => _JourneyActiveScreenState();
}

class _JourneyActiveScreenState extends ConsumerState<JourneyActiveScreen> {
  bool _busy = false;

  Future<void> _checkIn(String id) async {
    setState(() => _busy = true);
    try {
      final location = await ref.read(locationServiceProvider).getCurrentFix();
      await ref.read(journeyRepositoryProvider).checkIn(
            id,
            latitude: location.fix?.latitude,
            longitude: location.fix?.longitude,
          );
      ref.invalidate(journeyDetailProvider(id));
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close(String id, Future<Object> Function() action, String message) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(journeyDetailProvider(id));
      ref.invalidate(activeJourneysProvider);
      _snack(message);
      if (mounted) context.pop();
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.journeyId == null) {
      final active = ref.watch(activeJourneysProvider);
      return Scaffold(
        appBar: AppBar(title: const Text('Journey')),
        body: active.when(
          loading: () => const LoadingView(message: 'Loading journeys…'),
          error: (e, _) => ErrorView(
            message: '$e',
            onRetry: () => ref.invalidate(activeJourneysProvider),
          ),
          data: (list) => list.isEmpty
              ? EmptyState(
                  icon: Icons.directions_walk,
                  title: 'No active journey',
                  message: 'Start a journey to have your check-ins monitored.',
                  actionLabel: 'New journey',
                  onAction: () => context.push(AppRoutes.journeyCreate),
                )
              : _detail(context, list.first),
        ),
      );
    }
    final detail = ref.watch(journeyDetailProvider(widget.journeyId!));
    return Scaffold(
      appBar: AppBar(title: const Text('Journey')),
      body: detail.when(
        loading: () => const LoadingView(message: 'Loading journey…'),
        error: (e, _) => ErrorView(
          message: '$e',
          onRetry: () => ref.invalidate(journeyDetailProvider(widget.journeyId!)),
        ),
        data: (d) => _detail(context, d.journey, checkIns: d.checkIns),
      ),
    );
  }

  Widget _detail(BuildContext context, Journey journey, {List<JourneyCheckIn>? checkIns}) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSizes.gutter),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${journey.originLabel ?? 'Origin'} → '
                      '${journey.destinationLabel ?? 'Destination'}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  StatusPill(
                    label: journey.status,
                    tone: journey.isOpen ? PillTone.info : PillTone.neutral,
                    dense: true,
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.gapSm),
              Text('Check-in every ${journey.checkInIntervalMinutes} min',
                  style: theme.textTheme.bodySmall),
              if (journey.nextCheckInAt != null)
                Text('Next check-in: ${journey.nextCheckInAt}',
                    style: theme.textTheme.bodySmall),
              if (journey.deviationMeters != null)
                Text('Deviation: ${journey.deviationMeters} m',
                    style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: AppSizes.gapXl),
        if (journey.isOpen) ...[
          FilledButton.icon(
            onPressed: _busy ? null : () => _checkIn(journey.id),
            icon: const Icon(Icons.check),
            label: const Text('Check in now'),
          ),
          const SizedBox(height: AppSizes.gapMd),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _close(journey.id,
                          () => ref.read(journeyRepositoryProvider).arrive(journey.id),
                          'Journey marked as arrived.'),
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Arrived'),
                ),
              ),
              const SizedBox(width: AppSizes.gapMd),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _close(journey.id,
                          () => ref.read(journeyRepositoryProvider).cancel(journey.id),
                          'Journey cancelled.'),
                  icon: const Icon(Icons.close),
                  label: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSizes.gapXl),
        if (checkIns != null) ...[
          const SectionHeader(title: 'Check-ins'),
          if (checkIns.isEmpty)
            AppCard(
              child: Text('No check-ins recorded yet.',
                  style: Theme.of(context).textTheme.bodySmall),
            )
          else
            for (final checkIn in checkIns)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSizes.gapSm),
                child: AppCard(
                  padding: const EdgeInsets.all(AppSizes.gapMd),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 18),
                      const SizedBox(width: AppSizes.gapSm),
                      Expanded(
                        child: Text(
                          checkIn.latitude != null
                              ? '${checkIn.latitude!.toStringAsFixed(4)}, '
                                  '${checkIn.longitude!.toStringAsFixed(4)}'
                              : checkIn.note ?? 'Check-in',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      Text(checkIn.checkedInAt ?? '', style: theme.textTheme.labelSmall),
                    ],
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

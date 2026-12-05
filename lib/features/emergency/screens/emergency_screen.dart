import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/emergency.dart';
import '../../../core/models/protection.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../providers/emergency_providers.dart';

/// The active-emergency dashboard: incident detail, location pings, per-recipient
/// notification delivery states and the close-out actions.
class EmergencyScreen extends ConsumerStatefulWidget {
  const EmergencyScreen({super.key});

  @override
  ConsumerState<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends ConsumerState<EmergencyScreen> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    await action();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(emergencyControllerProvider);
    final controller = ref.read(emergencyControllerProvider.notifier);
    final incident = state.incident;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency'),
        actions: [
          if (incident != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _busy ? null : () => _run(controller.refreshDetail),
            ),
        ],
      ),
      body: SafeArea(
        child: incident == null
            ? EmptyState(
                icon: Icons.verified_user_outlined,
                title: 'No active emergency',
                message: state.errorMessage ??
                    'When you raise an alert it will appear here with live delivery status.',
                actionLabel: 'Back to home',
                onAction: () => context.go(AppRoutes.app),
              )
            : ListView(
                padding: const EdgeInsets.all(AppSizes.gutter),
                children: [
                  if (state.phase == EmergencyPhase.failed && state.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSizes.gapLg),
                      child: AppCard(
                        borderColor: Theme.of(context).colorScheme.error,
                        child: Text(state.errorMessage!),
                      ),
                    ),
                  _IncidentHeader(incident: incident),
                  const SizedBox(height: AppSizes.gapLg),
                  _DetailGrid(incident: incident),
                  const SizedBox(height: AppSizes.gapXl),
                  const SectionHeader(title: 'Alert delivery'),
                  _Notifications(detail: state.detail, localResults: state.smsResults),
                  const SizedBox(height: AppSizes.gapXl),
                  const SectionHeader(title: 'Location pings'),
                  _Pings(detail: state.detail),
                  const SizedBox(height: AppSizes.gapXl),
                  if (incident.isOpen) _Actions(busy: _busy, onRun: _run),
                  const SizedBox(height: AppSizes.gapXxl),
                ],
              ),
      ),
    );
  }
}

class _IncidentHeader extends StatelessWidget {
  const _IncidentHeader({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      borderColor: incident.isOpen ? theme.colorScheme.error.withValues(alpha: 0.4) : null,
      child: Row(
        children: [
          Icon(Icons.sos, color: theme.colorScheme.error, size: AppSizes.iconLg),
          const SizedBox(width: AppSizes.gapMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(incident.incidentCode, style: theme.textTheme.titleMedium),
                Text(
                  '${incident.triggerType}${incident.silent ? ' • silent' : ''}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          StatusPill(
            label: incident.status,
            tone: incident.isOpen ? PillTone.danger : PillTone.neutral,
          ),
        ],
      ),
    );
  }
}

class _DetailGrid extends StatelessWidget {
  const _DetailGrid({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      (
        'Location',
        incident.latitude != null && incident.longitude != null
            ? '${incident.latitude!.toStringAsFixed(4)}, ${incident.longitude!.toStringAsFixed(4)}'
            : 'Unavailable at trigger time'
      ),
      ('Battery', incident.batteryLevel != null ? '${incident.batteryLevel}%' : 'Unknown'),
      ('Network', incident.networkType ?? 'Unknown'),
      ('Recording', incident.recordingStatus),
      ('Activated', incident.activatedAt ?? '—'),
    ];
    return AppCard(
      child: Column(
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSizes.gapXs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(row.$1,
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                  Expanded(
                    child: Text(row.$2,
                        style: Theme.of(context).textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Notifications extends StatelessWidget {
  const _Notifications({required this.detail, required this.localResults});

  final IncidentDetail? detail;
  final List<SmsDispatchResult> localResults;

  @override
  Widget build(BuildContext context) {
    final notifications = detail?.notifications ?? const <IncidentNotification>[];
    if (notifications.isEmpty && localResults.isEmpty) {
      return AppCard(
        child: Text(
          'No notification records yet. Contacts are texted from your phone; delivery '
          'state appears here once reported.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    if (notifications.isNotEmpty) {
      return Column(
        children: [
          for (final n in notifications)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.gapSm),
              child: AppCard(
                padding: const EdgeInsets.all(AppSizes.gapMd),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${n.channel} • ${n.recipient ?? 'unknown'}',
                              style: Theme.of(context).textTheme.titleSmall),
                          if (n.detail != null)
                            Text(n.detail!,
                                style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                    StatusPill(label: n.status, tone: _tone(n.status), dense: true),
                  ],
                ),
              ),
            ),
        ],
      );
    }
    // Fall back to the local native results when the server has no rows yet.
    return Column(
      children: [
        for (final result in localResults)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizes.gapSm),
            child: AppCard(
              padding: const EdgeInsets.all(AppSizes.gapMd),
              child: Row(
                children: [
                  Expanded(child: Text(result.recipient)),
                  StatusPill(label: result.status, tone: _tone(result.status), dense: true),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static PillTone _tone(String status) {
    switch (status) {
      case DeliveryStatus.delivered:
      case DeliveryStatus.acknowledged:
        return PillTone.success;
      case DeliveryStatus.failed:
        return PillTone.danger;
      case DeliveryStatus.submitted:
        return PillTone.info;
      default:
        return PillTone.neutral;
    }
  }
}

class _Pings extends StatelessWidget {
  const _Pings({required this.detail});

  final IncidentDetail? detail;

  @override
  Widget build(BuildContext context) {
    final pings = detail?.pings ?? const <IncidentPing>[];
    if (pings.isEmpty) {
      return AppCard(
        child: Text('No location pings recorded.',
            style: Theme.of(context).textTheme.bodySmall),
      );
    }
    return AppCard(
      child: Column(
        children: [
          for (final ping in pings)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.my_location, size: 18),
              title: Text(
                '${ping.latitude.toStringAsFixed(4)}, ${ping.longitude.toStringAsFixed(4)}',
              ),
              subtitle: Text(ping.recordedAt ?? ''),
            ),
        ],
      ),
    );
  }
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.busy, required this.onRun});

  final bool busy;
  final Future<void> Function(Future<void> Function()) onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(emergencyControllerProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: busy ? null : () => onRun(controller.resolveIncident),
          icon: const Icon(Icons.check_circle_outline),
          label: const Text('Mark as resolved'),
        ),
        const SizedBox(height: AppSizes.gapMd),
        OutlinedButton.icon(
          onPressed: busy ? null : () => onRun(controller.markFalseAlarm),
          icon: const Icon(Icons.report_gmailerrorred_outlined),
          label: const Text('This was a false alarm'),
        ),
      ],
    );
  }
}

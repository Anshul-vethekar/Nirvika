import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/emergency.dart';
import '../../../core/models/protection.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/countdown_ring.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../emergency/providers/emergency_providers.dart';
import '../../emergency_contacts/providers/contact_providers.dart';
import '../../safe_routes/providers/safe_route_providers.dart';
import '../providers/dashboard_providers.dart';
import '../widgets/protection_status_card.dart';
import '../widgets/sos_button.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  StreamSubscription<NativeDetectionEvent>? _detections;

  @override
  void initState() {
    super.initState();
    // Route native detections through the SAME shared emergency flow.
    _detections = ref.read(nativeBridgeProvider).detections.listen(_onDetection);
  }

  @override
  void dispose() {
    _detections?.cancel();
    super.dispose();
  }

  void _onDetection(NativeDetectionEvent event) {
    switch (event.type) {
      case 'FALL':
        _confirmFall();
        break;
      case 'SHAKE':
      case 'VOICE_PHRASE':
      case 'VOLUME_BUTTON':
        ref.read(emergencyControllerProvider.notifier).raise(event.type);
        break;
      default:
        break;
    }
  }

  Future<void> _confirmFall() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Possible fall detected'),
        content: const Text('A fall was detected. Raise an emergency alert now?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('I am ok')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send SOS')),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(emergencyControllerProvider.notifier).raise('FALL');
    }
  }

  @override
  Widget build(BuildContext context) {
    final emergency = ref.watch(emergencyControllerProvider);
    final user = ref.watch(authControllerProvider).user;
    final connectivity = ref.watch(connectivityProvider);
    final isOnline = connectivity.maybeWhen(data: (c) => c.isOnline, orElse: () => true);

    if (emergency.phase == EmergencyPhase.countdown) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.gapXl),
            child: Center(
              child: CountdownRing(
                totalSeconds: emergency.remainingSeconds + 1,
                remainingSeconds: emergency.remainingSeconds,
                onCancel: () =>
                    ref.read(emergencyControllerProvider.notifier).cancelCountdown(),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('NIRVIKA'),
            Text(
              user?.fullName.isNotEmpty == true ? 'Hello, ${user!.fullName}' : 'Stay safe',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(recentIncidentsProvider),
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            if (!isOnline) const _OfflineBanner(),
            if (emergency.phase == EmergencyPhase.active ||
                emergency.phase == EmergencyPhase.failed)
              _EmergencyBanner(
                state: emergency,
                onOpen: () => context.push(AppRoutes.emergency),
              ),
            const ProtectionStatusCard(),
            const SizedBox(height: AppSizes.gapXl),
            Center(
              child: SosButton(
                enabled: !emergency.isBusy,
                onPressed: () =>
                    ref.read(emergencyControllerProvider.notifier).raise('MANUAL'),
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            Center(
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.duress),
                icon: const Icon(Icons.lock_outline, size: 16),
                label: const Text('Enter a PIN'),
              ),
            ),
            const SizedBox(height: AppSizes.gapMd),
            const _StatusChips(),
            const SizedBox(height: AppSizes.gapXl),
            const _QuickContacts(),
            const SizedBox(height: AppSizes.gapXl),
            const _Shortcuts(),
            const SizedBox(height: AppSizes.gapXl),
            const _NearbySafePlaces(),
            const SizedBox(height: AppSizes.gapXl),
            const _RecentActivity(),
            const SizedBox(height: AppSizes.gapXxl),
          ],
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.gapLg),
      padding: const EdgeInsets.all(AppSizes.gapMd),
      decoration: BoxDecoration(
        color: theme.colorScheme.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, color: theme.colorScheme.error),
          const SizedBox(width: AppSizes.gapSm),
          const Expanded(child: Text('Offline — showing cached data')),
        ],
      ),
    );
  }
}

class _EmergencyBanner extends StatelessWidget {
  const _EmergencyBanner({required this.state, required this.onOpen});

  final EmergencyState state;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final failed = state.phase == EmergencyPhase.failed;
    if (state.silent && !failed) {
      // A silent (duress / silent-SOS) emergency must not flash a conspicuous red
      // screen. Offer discreet access to the detail instead.
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSizes.gapLg),
        child: AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.gutter,
            vertical: AppSizes.gapSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text('Alert is running in the background.',
                    style: theme.textTheme.bodySmall),
              ),
              TextButton(
                onPressed: onOpen,
                child: const Text('Details'),
              ),
            ],
          ),
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.gapLg),
      padding: const EdgeInsets.all(AppSizes.gapLg),
      decoration: BoxDecoration(
        color: theme.colorScheme.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(failed ? Icons.error_outline : Icons.sos, color: theme.colorScheme.error),
              const SizedBox(width: AppSizes.gapSm),
              Expanded(
                child: Text(
                  failed ? 'Emergency could not be raised' : 'Emergency active',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          if (failed && state.errorMessage != null) ...[
            const SizedBox(height: AppSizes.gapXs),
            Text(state.errorMessage!, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: AppSizes.gapSm),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: onOpen,
              child: const Text('View status'),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChips extends ConsumerWidget {
  const _StatusChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connectivity = ref.watch(connectivityProvider);
    final location = ref.watch(currentLocationProvider);
    final networkLabel = connectivity.maybeWhen(data: (c) => c.label, orElse: () => 'Checking…');
    final gpsTone = location.maybeWhen(
      data: (r) => r.hasFix ? PillTone.success : PillTone.warning,
      orElse: () => PillTone.neutral,
    );
    final gpsLabel = location.maybeWhen(
      data: (r) => r.hasFix ? 'GPS ready' : 'No GPS fix',
      orElse: () => 'GPS checking…',
    );
    return Wrap(
      spacing: AppSizes.gapSm,
      runSpacing: AppSizes.gapSm,
      children: [
        StatusPill(
          label: networkLabel,
          tone: networkLabel == 'Offline' ? PillTone.danger : PillTone.info,
          icon: Icons.wifi,
          dense: true,
        ),
        StatusPill(label: gpsLabel, tone: gpsTone, icon: Icons.gps_fixed, dense: true),
      ],
    );
  }
}

class _QuickContacts extends ConsumerWidget {
  const _QuickContacts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Quick contacts',
          trailing: TextButton(
            onPressed: () => context.push(AppRoutes.contacts),
            child: const Text('Manage'),
          ),
        ),
        contacts.when(
          loading: () => const Center(child: Padding(
            padding: EdgeInsets.all(AppSizes.gapMd),
            child: CircularProgressIndicator(),
          )),
          error: (e, _) => Text('Could not load contacts: $e'),
          data: (list) {
            if (list.isEmpty) {
              return AppCard(
                child: Text(
                  'No emergency contacts yet. Add one so alerts have somewhere to go.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              );
            }
            return SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(width: AppSizes.gapMd),
                itemBuilder: (context, index) {
                  final contact = list[index];
                  return SizedBox(
                    width: 72,
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          child: Text(contact.name.isNotEmpty ? contact.name[0] : '?'),
                        ),
                        const SizedBox(height: AppSizes.gapXs),
                        Text(
                          contact.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    const items = [
      (label: 'Safe routes', icon: Icons.alt_route, route: AppRoutes.routePlan),
      (label: 'Journey Guard', icon: Icons.directions_walk, route: AppRoutes.journeyList),
      (label: 'Report area', icon: Icons.campaign_outlined, route: AppRoutes.communityReport),
      (label: 'Evidence', icon: Icons.folder_special_outlined, route: AppRoutes.evidence),
      (label: 'History', icon: Icons.history, route: AppRoutes.history),
      (label: 'Protection', icon: Icons.shield_outlined, route: AppRoutes.protection),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Shortcuts'),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: AppSizes.gapMd,
          mainAxisSpacing: AppSizes.gapMd,
          childAspectRatio: 1.05,
          children: [
            for (final item in items)
              AppCard(
                onTap: () => context.push(item.route),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(item.icon, size: AppSizes.iconLg),
                    const SizedBox(height: AppSizes.gapSm),
                    Text(
                      item.label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _NearbySafePlaces extends ConsumerWidget {
  const _NearbySafePlaces();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(nearbySafePlacesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Nearby safe places'),
        places.when(
          loading: () => const Center(child: Padding(
            padding: EdgeInsets.all(AppSizes.gapMd),
            child: CircularProgressIndicator(),
          )),
          error: (e, _) => AppCard(child: Text('Safe places unavailable: $e')),
          data: (list) {
            if (list.isEmpty) {
              return AppCard(
                child: Text(
                  'No safe places found nearby, or location is unavailable.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              );
            }
            return Column(
              children: [
                for (final place in list.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
                    child: AppCard(
                      child: Row(
                        children: [
                          const Icon(Icons.local_police_outlined),
                          const SizedBox(width: AppSizes.gapMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(place.name,
                                    style: Theme.of(context).textTheme.titleSmall),
                                Text('${place.category} • ${place.distanceMeters.round()} m',
                                    style: Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                          ),
                          if (place.open24h)
                            const StatusPill(label: '24h', tone: PillTone.success, dense: true),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _RecentActivity extends ConsumerWidget {
  const _RecentActivity();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incidents = ref.watch(recentIncidentsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Recent activity'),
        incidents.when(
          loading: () => const Center(child: Padding(
            padding: EdgeInsets.all(AppSizes.gapMd),
            child: CircularProgressIndicator(),
          )),
          error: (e, _) => AppCard(child: Text('Activity unavailable: $e')),
          data: (list) {
            if (list.isEmpty) {
              return AppCard(
                child: Text('No emergencies recorded. That is a good thing.',
                    style: Theme.of(context).textTheme.bodyMedium),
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
      ],
    );
  }
}

class _IncidentTile extends StatelessWidget {
  const _IncidentTile({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.sos_outlined),
          const SizedBox(width: AppSizes.gapMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(incident.incidentCode,
                    style: Theme.of(context).textTheme.titleSmall),
                Text('${incident.triggerType} • ${incident.status}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          StatusPill(
            label: incident.status,
            tone: incident.isOpen ? PillTone.danger : PillTone.neutral,
            dense: true,
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/community.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../data/community_repository.dart';
import '../providers/community_providers.dart';

/// Submits a community safety report and shows nearby reports.
class CommunityReportScreen extends ConsumerStatefulWidget {
  const CommunityReportScreen({super.key});

  @override
  ConsumerState<CommunityReportScreen> createState() => _CommunityReportScreenState();
}

class _CommunityReportScreenState extends ConsumerState<CommunityReportScreen> {
  final _description = TextEditingController();
  String? _category;
  String _riskLevel = 'MEDIUM';
  bool _anonymous = true;
  bool _saving = false;
  String? _error;

  static const List<String> _risks = ['LOW', 'MEDIUM', 'HIGH'];

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_category == null) {
      setState(() => _error = 'Choose a category.');
      return;
    }
    if (_description.text.trim().isEmpty) {
      setState(() => _error = 'Describe what you observed.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final location = await ref.read(locationServiceProvider).getCurrentFix();
      if (!location.hasFix) {
        setState(() {
          _saving = false;
          _error = 'A location is required to place the report on the map.';
        });
        return;
      }
      final fix = location.fix!;
      await ref.read(communityRepositoryProvider).create(
            CreateReportRequest(
              category: _category!,
              description: _description.text.trim(),
              latitude: fix.latitude,
              longitude: fix.longitude,
              riskLevel: _riskLevel,
              anonymous: _anonymous,
            ),
          );
      ref.invalidate(myReportsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted for moderation.')),
        );
        context.pop();
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(reportCategoriesProvider);
    final location = ref.watch(currentLocationProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Report an area'),
        actions: [
          IconButton(
            icon: const Icon(Icons.folder_copy_outlined),
            tooltip: 'My reports',
            onPressed: () => context.push(AppRoutes.communityMine),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            const SectionHeader(
              title: 'What happened here?',
              subtitle: 'Reports are reviewed before they appear publicly',
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  categories.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('Could not load categories: $e'),
                    data: (list) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Category', style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: AppSizes.gapSm),
                        Wrap(
                          spacing: AppSizes.gapSm,
                          runSpacing: AppSizes.gapSm,
                          children: [
                            for (final option in list)
                              ChoiceChip(
                                label: Text(option.label),
                                selected: _category == option.value,
                                onSelected: (_) =>
                                    setState(() => _category = option.value),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSizes.gapLg),
                  TextField(
                    controller: _description,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const SectionHeader(title: 'Severity'),
            AppCard(
              child: Wrap(
                spacing: AppSizes.gapSm,
                children: [
                  for (final risk in _risks)
                    ChoiceChip(
                      label: Text(risk),
                      selected: _riskLevel == risk,
                      onSelected: (_) => setState(() => _riskLevel = risk),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            AppCard(
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Post anonymously'),
                subtitle: const Text('Your name is not shown with the report.'),
                value: _anonymous,
                onChanged: (v) => setState(() => _anonymous = v),
              ),
            ),
            const SizedBox(height: AppSizes.gapSm),
            Text(
              location.maybeWhen(
                data: (r) => r.hasFix
                    ? 'Location attached: ${r.fix!.latitude.toStringAsFixed(4)}, '
                        '${r.fix!.longitude.toStringAsFixed(4)}'
                    : 'No location fix — a report needs your position.',
                orElse: () => 'Checking your location…',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSizes.gapMd),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: AppSizes.gapXl),
            PrimaryButton(
              label: 'Submit report',
              icon: Icons.campaign_outlined,
              loading: _saving,
              onPressed: _submit,
            ),
            const SizedBox(height: AppSizes.gapXl),
            const SectionHeader(title: 'Nearby reports'),
            const _NearbyReports(),
          ],
        ),
      ),
    );
  }
}

class _NearbyReports extends ConsumerWidget {
  const _NearbyReports();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(currentLocationProvider);
    return location.maybeWhen(
      data: (r) {
        if (!r.hasFix) {
          return AppCard(
            child: Text('Enable location to see nearby reports.',
                style: Theme.of(context).textTheme.bodyMedium),
          );
        }
        final markers = ref.watch(safetyMapProvider(
          (lat: r.fix!.latitude, lng: r.fix!.longitude),
        ));
        return markers.when(
          loading: () => const Center(child: Padding(
            padding: EdgeInsets.all(AppSizes.gapMd),
            child: CircularProgressIndicator(),
          )),
          error: (e, _) => AppCard(child: Text('Could not load nearby reports: $e')),
          data: (list) {
            if (list.isEmpty) {
              return AppCard(
                child: Text('No community reports nearby.',
                    style: Theme.of(context).textTheme.bodyMedium),
              );
            }
            return Column(
              children: [
                for (final marker in list.take(8))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSizes.gapSm),
                    child: _MarkerTile(marker: marker),
                  ),
              ],
            );
          },
        );
      },
      orElse: () => const Padding(
        padding: EdgeInsets.all(AppSizes.gapMd),
        child: CircularProgressIndicator(),
      ),
    );
  }
}

class _MarkerTile extends StatelessWidget {
  const _MarkerTile({required this.marker});

  final CommunityMapMarker marker;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.gapMd),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(marker.label, style: Theme.of(context).textTheme.titleSmall),
                if (marker.description != null)
                  Text(marker.description!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          StatusPill(
            label: marker.riskLevel,
            tone: marker.riskLevel == 'HIGH'
                ? PillTone.danger
                : (marker.riskLevel == 'MEDIUM' ? PillTone.warning : PillTone.neutral),
            dense: true,
          ),
        ],
      ),
    );
  }
}

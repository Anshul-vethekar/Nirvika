import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/community.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/status_pill.dart';
import '../providers/community_providers.dart';

/// The user's own community reports, with the option to archive one.
class CommunityMineScreen extends ConsumerWidget {
  const CommunityMineScreen({super.key});

  Future<void> _archive(BuildContext context, WidgetRef ref, CommunityReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive report?'),
        content: const Text('The report will be removed from the public map.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Archive')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(communityRepositoryProvider).archive(report.id);
      ref.invalidate(myReportsProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(myReportsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My reports')),
      body: SafeArea(
        child: reports.when(
          loading: () => const LoadingView(message: 'Loading reports…'),
          error: (e, _) => ErrorView(
            message: '$e',
            onRetry: () => ref.invalidate(myReportsProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const EmptyState(
                icon: Icons.campaign_outlined,
                title: 'No reports yet',
                message: 'Community reports you submit will be listed here.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(AppSizes.gutter),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSizes.gapMd),
              itemBuilder: (context, index) {
                final report = list[index];
                return AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(report.label,
                                style: Theme.of(context).textTheme.titleSmall),
                          ),
                          StatusPill(label: report.status, tone: _tone(report.status), dense: true),
                        ],
                      ),
                      const SizedBox(height: AppSizes.gapXs),
                      Text(report.description, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: AppSizes.gapSm),
                      Row(
                        children: [
                          StatusPill(label: report.riskLevel, tone: PillTone.neutral, dense: true),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => _archive(context, ref, report),
                            icon: const Icon(Icons.archive_outlined, size: 16),
                            label: const Text('Archive'),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  static PillTone _tone(String status) {
    switch (status) {
      case 'APPROVED':
        return PillTone.success;
      case 'REJECTED':
        return PillTone.danger;
      default:
        return PillTone.warning;
    }
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/providers/permission_providers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/status_pill.dart';

/// Explains *why* each permission is needed and shows its real granted/denied state.
/// Never renders green unless the OS actually reports the permission as granted.
class PermissionList extends ConsumerWidget {
  const PermissionList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissions = ref.watch(permissionsProvider);
    return permissions.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSizes.gapXl),
        child: LoadingView(message: 'Checking permissions…'),
      ),
      error: (e, _) => ErrorView(
        message: '$e',
        onRetry: () => ref.invalidate(permissionsProvider),
      ),
      data: (items) => Column(
        children: [
          for (final info in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
              child: _PermissionTile(info: info, ref: ref),
            ),
        ],
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({required this.info, required this.ref});

  final PermissionInfo info;
  final WidgetRef ref;

  Future<void> _request(BuildContext context) async {
    final result = await requestAppPermission(info.type);
    ref.invalidate(permissionsProvider);
    if (context.mounted && result == PermissionStatus.denied) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${info.label} was not granted.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final granted = info.isGranted;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(info.label, style: theme.textTheme.titleSmall),
              ),
              StatusPill(
                label: info.statusLabel,
                dense: true,
                tone: granted ? PillTone.success : PillTone.warning,
                icon: granted ? Icons.check : Icons.warning_amber,
              ),
            ],
          ),
          const SizedBox(height: AppSizes.gapSm),
          Text(
            info.why,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
          if (!granted) ...[
            const SizedBox(height: AppSizes.gapSm),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _request(context),
                icon: const Icon(Icons.lock_open, size: 16),
                label: const Text('Grant'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

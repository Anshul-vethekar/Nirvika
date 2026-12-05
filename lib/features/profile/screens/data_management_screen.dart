import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/section_header.dart';
import '../../authentication/providers/auth_providers.dart';

/// Local data controls plus the (destructive) account deletion. Deletion requires an
/// explicit typed confirmation and reports the backend result honestly.
class DataManagementScreen extends ConsumerStatefulWidget {
  const DataManagementScreen({super.key});

  @override
  ConsumerState<DataManagementScreen> createState() => _DataManagementScreenState();
}

class _DataManagementScreenState extends ConsumerState<DataManagementScreen> {
  bool _clearing = false;
  bool _deleting = false;
  String? _message;

  Future<void> _clearCache() async {
    setState(() {
      _clearing = true;
      _message = null;
    });
    await ref.read(localCacheProvider).clear();
    if (mounted) {
      setState(() {
        _clearing = false;
        _message = 'Local cache cleared on this device.';
      });
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await _confirmDeletion();
    if (confirmed != true) return;
    setState(() {
      _deleting = true;
      _message = null;
    });
    try {
      await ref.read(authRepositoryProvider).deleteAccount();
      await ref.read(authControllerProvider.notifier).logout();
      // The router redirects to the welcome screen once the session is cleared.
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<bool?> _confirmDeletion() async {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'This permanently deletes your NIRVIKA account, emergency contacts and '
          'evidence metadata on the server. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Data management')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            if (_message != null) ...[
              AppCard(child: Text(_message!)),
              const SizedBox(height: AppSizes.gapLg),
            ],
            const SectionHeader(
              title: 'Local data',
              subtitle: 'Stored on this device only',
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Offline cache', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSizes.gapXs),
                  Text(
                    'Recent activity and evidence metadata are cached so the app can show '
                    'them offline. Clearing is safe; they will be re-downloaded.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSizes.gapMd),
                  OutlinedButton.icon(
                    onPressed: _clearing ? null : _clearCache,
                    icon: _clearing
                        ? const SizedBox(
                            height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.cleaning_services_outlined),
                    label: const Text('Clear local cache'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapXl),
            const SectionHeader(title: 'Danger zone', subtitle: 'Irreversible actions'),
            AppCard(
              borderColor: theme.colorScheme.error.withValues(alpha: 0.3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Delete account', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSizes.gapXs),
                  Text(
                    'Removes your account and associated server data, then signs you out.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSizes.gapMd),
                  PrimaryButton(
                    label: 'Delete my account',
                    icon: Icons.delete_forever_outlined,
                    loading: _deleting,
                    color: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                    onPressed: _deleteAccount,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

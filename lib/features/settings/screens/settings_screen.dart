import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../authentication/providers/auth_providers.dart';

/// Settings hub: profile, safety configuration, privacy and account actions.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            AppCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    child: Text(
                      user?.fullName.isNotEmpty == true ? user!.fullName[0] : '?',
                    ),
                  ),
                  const SizedBox(width: AppSizes.gapLg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.fullName ?? 'Your profile',
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(user?.phone ?? '',
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const SectionHeader(title: 'Account'),
            _Tile(
              icon: Icons.person_outline,
              label: 'Edit profile',
              onTap: () => context.push(AppRoutes.profileEdit),
            ),
            _Tile(
              icon: Icons.shield_outlined,
              label: 'Protection & PINs',
              onTap: () => context.push(AppRoutes.protection),
            ),
            _Tile(
              icon: Icons.contacts_outlined,
              label: 'Emergency contacts',
              onTap: () => context.push(AppRoutes.contacts),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const SectionHeader(title: 'Safety preferences'),
            _Tile(
              icon: Icons.tune,
              label: 'Recording preferences',
              onTap: () => context.push(AppRoutes.recordingPrefs),
            ),
            _Tile(
              icon: Icons.notifications_outlined,
              label: 'Notifications',
              onTap: () => context.push(AppRoutes.notifications),
            ),
            _Tile(
              icon: Icons.lock_outline,
              label: 'Permissions',
              onTap: () => context.push(AppRoutes.permissions),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const SectionHeader(title: 'Data & support'),
            _Tile(
              icon: Icons.privacy_tip_outlined,
              label: 'Privacy',
              onTap: () => context.push(AppRoutes.privacy),
            ),
            _Tile(
              icon: Icons.storage_outlined,
              label: 'Data management',
              onTap: () => context.push(AppRoutes.dataManagement),
            ),
            _Tile(
              icon: Icons.help_outline,
              label: 'Help',
              onTap: () => context.push(AppRoutes.help),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const _AboutCard(),
            const SizedBox(height: AppSizes.gapLg),
            OutlinedButton.icon(
              onPressed: () => ref.read(authControllerProvider.notifier).logout(),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
            const SizedBox(height: AppSizes.gapXxl),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.gapSm),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.gutter,
          vertical: AppSizes.gapMd,
        ),
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: AppSizes.gapMd),
            Expanded(child: Text(label, style: Theme.of(context).textTheme.titleSmall)),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        final version = snapshot.hasData
            ? '${snapshot.data!.version} (${snapshot.data!.buildNumber})'
            : '—';
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('About NIRVIKA', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: AppSizes.gapXs),
              Text('Version $version', style: Theme.of(context).textTheme.bodySmall),
              Text('Backend: ${AppConfig.apiBaseUrl}',
                  style: Theme.of(context).textTheme.bodySmall),
              Text(
                AppConfig.isMapsConfigured
                    ? 'Maps: configured'
                    : 'Maps: not configured (text fallback in use)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    );
  }
}

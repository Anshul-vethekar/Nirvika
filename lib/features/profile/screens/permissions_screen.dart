import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/section_header.dart';
import '../widgets/permission_list.dart';

/// The permissions dashboard: shows the *real* state of every capability and lets the
/// user grant each one, with the plain-language reason why it is needed.
class PermissionsScreen extends ConsumerWidget {
  const PermissionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Permissions')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: const [
            SectionHeader(
              title: 'What NIRVIKA can access',
              subtitle:
                  'Each entry reflects the actual operating-system state — nothing here '
                  'is shown as granted unless it truly is.',
            ),
            PermissionList(),
          ],
        ),
      ),
    );
  }
}

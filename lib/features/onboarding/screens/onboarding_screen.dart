import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/models/protection.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/permission_providers.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../emergency_contacts/providers/contact_providers.dart';
import '../../emergency_contacts/widgets/contacts_body.dart';
import '../../profile/widgets/permission_list.dart';
import '../../protection_mode/providers/protection_providers.dart';
import '../../protection_mode/widgets/protection_settings_form.dart';

/// Multi-step first-run wizard. Each step explains why its permission or setting is
/// needed; the final step shows each capability's *real* status before finishing.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const int _stepCount = 6;
  int _step = 0;
  bool _saving = false;
  String? _error;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  late ProtectionOptions _options;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).user;
    _nameController.text = user?.fullName ?? '';
    _emailController.text = user?.email ?? '';
    _options = ref.read(protectionOptionsProvider);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final repo = ref.read(authRepositoryProvider);
    try {
      final user = await repo.updateProfile(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim().isEmpty ? null : _emailController.text.trim(),
      );
      ref.read(authControllerProvider.notifier).updateUser(user);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _next() async {
    setState(() => _error = null);
    if (_step == 0) await _saveProfile();
    if (_step == 1) {
      final contacts = ref.read(contactsProvider);
      final hasContact = contacts.maybeWhen(
        data: (list) => list.isNotEmpty,
        orElse: () => false,
      );
      if (!hasContact) {
        setState(() => _error = 'Add at least one emergency contact to continue.');
        return;
      }
    }
    if (_step < _stepCount - 1) {
      setState(() => _step++);
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    try {
      await ref.read(protectionOptionsProvider.notifier).update(_options);
      await ref.read(authControllerProvider.notifier).completeOnboarding();
      if (mounted) context.go(AppRoutes.app);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool get _isLastStep => _step == _stepCount - 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Set up your protection'),
        leading: _step == 0
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _step--),
              ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Step ${_step + 1} of $_stepCount',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: AppSizes.gapSm),
                  LinearProgressIndicator(
                    value: (_step + 1) / _stepCount,
                    borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: AppSizes.gutter),
                children: [
                  _buildStep(context),
                  if (_error != null) ...[
                    const SizedBox(height: AppSizes.gapMd),
                    Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSizes.gutter),
              child: PrimaryButton(
                label: _isLastStep ? 'Finish setup' : 'Continue',
                loading: _saving,
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(BuildContext context) {
    switch (_step) {
      case 0:
        return _ProfileStep(name: _nameController, email: _emailController);
      case 1:
        return const _ContactsStep();
      case 2:
        return const _PermissionsStep();
      case 3:
        return ProtectionSettingsForm(
          options: _options,
          showVoicePhrase: true,
          onChanged: (o) => setState(() => _options = o),
        );
      case 4:
        return _RecordingStep(
          options: _options,
          onChanged: (o) => setState(() => _options = o),
        );
      default:
        return const _ReadinessStep();
    }
  }
}

class _ProfileStep extends StatelessWidget {
  const _ProfileStep({required this.name, required this.email});

  final TextEditingController name;
  final TextEditingController email;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Your profile',
          subtitle: 'So trusted contacts know who is alerting them',
        ),
        AppCard(
          child: Column(
            children: [
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: AppSizes.gapLg),
              TextField(
                controller: email,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContactsStep extends StatelessWidget {
  const _ContactsStep();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Emergency contacts',
          subtitle: 'Who should be alerted when you trigger an SOS',
        ),
        ContactsManager(),
      ],
    );
  }
}

class _PermissionsStep extends StatelessWidget {
  const _PermissionsStep();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Permissions',
          subtitle: 'Why NIRVIKA asks for each one',
        ),
        const PermissionList(),
      ],
    );
  }
}

class _RecordingStep extends StatelessWidget {
  const _RecordingStep({required this.options, required this.onChanged});

  final ProtectionOptions options;
  final ValueChanged<ProtectionOptions> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Recording preferences',
          subtitle: 'What to capture automatically during an incident',
        ),
        AppCard(
          child: Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Record audio'),
                subtitle: const Text('Capture ambient audio as evidence.'),
                value: options.recordAudio,
                onChanged: (v) => onChanged(options.copyWith(recordAudio: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Record video'),
                subtitle: const Text('Capture video where the camera is available.'),
                value: options.recordVideo,
                onChanged: (v) => onChanged(options.copyWith(recordVideo: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Text contacts automatically'),
                subtitle: const Text('Send the alert SMS to your contacts.'),
                value: options.smsToContacts,
                onChanged: (v) => onChanged(options.copyWith(smsToContacts: v)),
              ),
              const SizedBox(height: AppSizes.gapSm),
              Text(
                'Recording starts only when the platform grants the microphone/camera '
                'permission. If it cannot start, the app reports that honestly.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadinessStep extends ConsumerWidget {
  const _ReadinessStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permissions = ref.watch(permissionsProvider);
    final status = ref.watch(protectionStatusProvider);
    final messages = permissions.maybeWhen(
      data: (list) => list.where((p) => !p.isGranted).map((p) => p.label).toList(),
      orElse: () => const <String>[],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Readiness test',
          subtitle: 'What is actually working right now',
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ReadinessRow(
                label: 'Protection service',
                ok: status.isProtected,
                detail: status.statusReason,
              ),
              _ReadinessRow(
                label: 'Required permissions',
                ok: messages.isEmpty,
                detail: messages.isEmpty
                    ? 'All requested permissions granted.'
                    : 'Still needed: ${messages.join(', ')}',
              ),
              _ReadinessRow(
                label: 'Google Maps',
                ok: AppConfig.isMapsConfigured,
                detail: AppConfig.isMapsConfigured
                    ? 'Maps key configured.'
                    : 'No maps key — maps show a text fallback.',
              ),
              _ReadinessRow(
                label: 'Backend',
                ok: true,
                detail: AppConfig.apiBaseUrl,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({required this.label, required this.ok, required this.detail});

  final String label;
  final bool ok;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.gapSm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(detail, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSizes.gapMd),
          StatusPill(
            label: ok ? 'Ready' : 'Attention',
            tone: ok ? PillTone.success : PillTone.warning,
            dense: true,
          ),
        ],
      ),
    );
  }
}

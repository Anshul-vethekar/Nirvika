import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/protection.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/section_header.dart';
import '../../authentication/providers/auth_providers.dart';
import '../../dashboard/widgets/protection_status_card.dart';
import '../providers/protection_providers.dart';
import '../widgets/protection_settings_form.dart';

/// Live protection control: shows the real service status, starts/stops the native
/// service, edits the trigger settings and manages the emergency/duress PINs.
class ProtectionScreen extends ConsumerStatefulWidget {
  const ProtectionScreen({super.key});

  @override
  ConsumerState<ProtectionScreen> createState() => _ProtectionScreenState();
}

class _ProtectionScreenState extends ConsumerState<ProtectionScreen> {
  final _pinFormKey = GlobalKey<FormState>();
  final _emergencyPin = TextEditingController();
  final _duressPin = TextEditingController();
  bool _savingPins = false;
  String? _pinMessage;
  bool _busy = false;

  @override
  void dispose() {
    _emergencyPin.dispose();
    _duressPin.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final options = ref.read(protectionOptionsProvider);
    setState(() => _busy = true);
    final result = await ref.read(protectionStatusProvider.notifier).start(options);
    if (!mounted) return;
    setState(() => _busy = false);
    _reportAction(result, successText: 'Protection service started.');
  }

  Future<void> _stop() async {
    setState(() => _busy = true);
    final result = await ref.read(protectionStatusProvider.notifier).stop();
    if (!mounted) return;
    setState(() => _busy = false);
    _reportAction(result, successText: 'Protection service stopped.');
  }

  void _reportAction(NativeActionResult result, {required String successText}) {
    final String message;
    if (!result.available) {
      message = result.message ?? 'Native protection layer is unavailable on this build.';
    } else if (result.success) {
      message = successText;
    } else {
      message = result.message ?? 'The protection service reported a failure.';
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _savePins() async {
    if (!(_pinFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _savingPins = true;
      _pinMessage = null;
    });
    try {
      await ref.read(authRepositoryProvider).setPins(
            emergencyPin: _emergencyPin.text.trim().isEmpty ? null : _emergencyPin.text.trim(),
            duressPin: _duressPin.text.trim().isEmpty ? null : _duressPin.text.trim(),
          );
      if (mounted) {
        setState(() => _pinMessage = 'PINs updated.');
        _emergencyPin.clear();
        _duressPin.clear();
      }
    } on ApiException catch (e) {
      setState(() => _pinMessage = e.message);
    } finally {
      if (mounted) setState(() => _savingPins = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final options = ref.watch(protectionOptionsProvider);
    final status = ref.watch(protectionStatusProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Protection')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            const ProtectionStatusCard(),
            const SizedBox(height: AppSizes.gapLg),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Background service', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSizes.gapSm),
                  Text(
                    status.running
                        ? 'The service is running. You can stop it below.'
                        : 'The service is not running. Start it to enable shake, voice, '
                            'volume-key and fall detection.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSizes.gapMd),
                  if (status.running)
                    PrimaryButton(
                      label: 'Stop protection',
                      icon: Icons.stop_circle_outlined,
                      color: theme.colorScheme.error,
                      foregroundColor: theme.colorScheme.onError,
                      loading: _busy,
                      onPressed: _stop,
                    )
                  else
                    PrimaryButton(
                      label: 'Start protection',
                      icon: Icons.play_circle_outline,
                      loading: _busy,
                      onPressed: _start,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapXl),
            ProtectionSettingsForm(
              options: options,
              onChanged: (o) => ref.read(protectionOptionsProvider.notifier).update(o),
            ),
            const SizedBox(height: AppSizes.gapXl),
            const SectionHeader(
              title: 'PIN codes',
              subtitle: 'Used for quick, discreet triggering',
            ),
            AppCard(
              child: Form(
                key: _pinFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _emergencyPin,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Emergency PIN',
                        helperText: 'Opens the normal SOS countdown.',
                        prefixIcon: Icon(Icons.pin_outlined),
                      ),
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return null;
                        if (value.length < 4) return 'Use at least 4 digits';
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSizes.gapLg),
                    TextFormField(
                      controller: _duressPin,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Duress PIN',
                        helperText: 'Raises a silent alert with no SOS screen.',
                        prefixIcon: Icon(Icons.visibility_off_outlined),
                      ),
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return null;
                        if (value.length < 4) return 'Use at least 4 digits';
                        return null;
                      },
                    ),
                    if (_pinMessage != null) ...[
                      const SizedBox(height: AppSizes.gapSm),
                      Text(_pinMessage!, style: theme.textTheme.bodySmall),
                    ],
                    const SizedBox(height: AppSizes.gapMd),
                    PrimaryButton(
                      label: 'Save PINs',
                      loading: _savingPins,
                      onPressed: _savePins,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSizes.gapXl),
          ],
        ),
      ),
    );
  }
}

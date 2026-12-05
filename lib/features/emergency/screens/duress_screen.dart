import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/network/api_exception.dart';
import '../../authentication/providers/auth_providers.dart';
import '../providers/emergency_providers.dart';

/// Discreet PIN entry.
///
/// Behaviour, per the honesty constraints:
///  * a normal emergency PIN opens the usual SOS countdown;
///  * the duress PIN raises a *silent* alert with no conspicuous SOS screen and the
///    screen never claims to have unlocked the phone.
class DuressScreen extends ConsumerStatefulWidget {
  const DuressScreen({super.key});

  @override
  ConsumerState<DuressScreen> createState() => _DuressScreenState();
}

class _DuressScreenState extends ConsumerState<DuressScreen> {
  String _pin = '';
  bool _busy = false;
  String? _error;

  static const int _maxLength = 8;

  void _append(String digit) {
    if (_pin.length >= _maxLength) return;
    setState(() {
      _pin += digit;
      _error = null;
    });
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    if (_pin.length < 4) {
      setState(() => _error = 'Enter your PIN');
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await ref.read(authRepositoryProvider).verifyPin(_pin);
      if (!mounted) return;
      switch (result) {
        case 'EMERGENCY':
          context.pop();
          await ref.read(emergencyControllerProvider.notifier).raise('MANUAL');
          break;
        case 'DURESS':
          await ref
              .read(emergencyControllerProvider.notifier)
              .raise('DURESS_PIN', silent: true);
          if (!mounted) return;
          await _showNeutralAndExit();
          break;
        default:
          setState(() {
            _error = 'Incorrect PIN';
            _pin = '';
          });
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A deliberately bland screen so a silent alert is not visually announced. It does
  /// NOT claim to have unlocked the device.
  Future<void> _showNeutralAndExit() async {
    setState(() {
      _error = null;
      _pin = '';
    });
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSizes.gapLg),
          child: Text('Please wait a moment.', textAlign: TextAlign.center),
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Enter PIN')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.gutter),
          child: Column(
            children: [
              const SizedBox(height: AppSizes.gapLg),
              Text('Enter your PIN', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSizes.gapSm),
              Text(
                'Use your emergency PIN for a normal alert, or your duress PIN for a '
                'silent one.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: AppSizes.gapXl),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pin.length; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      height: 16,
                      width: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSizes.gapMd),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const Spacer(),
              _Keypad(
                onDigit: _busy ? null : _append,
                onBackspace: _busy ? null : _backspace,
                onSubmit: _busy ? null : _submit,
              ),
              const SizedBox(height: AppSizes.gapLg),
            ],
          ),
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({this.onDigit, this.onBackspace, this.onSubmit});

  final ValueChanged<String>? onDigit;
  final VoidCallback? onBackspace;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final d in row)
                _KeypButton(
                  label: d,
                  onTap: onDigit == null ? null : () => onDigit!(d),
                ),
            ],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _KeypButton(icon: Icons.backspace_outlined, onTap: onBackspace),
            _KeypButton(
              label: '0',
              onTap: onDigit == null ? null : () => onDigit!('0'),
            ),
            _KeypButton(icon: Icons.check, onTap: onSubmit, primary: true),
          ],
        ),
      ],
    );
  }
}

class _KeypButton extends StatelessWidget {
  const _KeypButton({this.label, this.icon, this.onTap, this.primary = false});

  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSizes.gapSm),
      child: SizedBox(
        height: 64,
        width: 64,
        child: Material(
          color: primary
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurface.withValues(alpha: 0.06),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Center(
              child: icon != null
                  ? Icon(icon,
                      color: primary ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface)
                  : Text(
                      label!,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: primary ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

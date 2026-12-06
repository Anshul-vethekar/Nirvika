import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../providers/auth_providers.dart';
import 'login_screen.dart' show AuthValidators;

/// Password recovery: request a code by mobile number, then set a new password.
/// The code is issued by the same honest OTP service used for registration, so no
/// SMS is ever claimed unless a gateway actually accepted it.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _sending = false;
  bool _submitting = false;
  bool _sent = false;
  bool _done = false;
  bool _obscure = true;
  OtpResponse? _otpInfo;
  String? _error;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    try {
      final info = await ref
          .read(authControllerProvider.notifier)
          .requestPasswordResetOtp(_phoneController.text.trim());
      if (!mounted) return;
      setState(() {
        _sent = true;
        _otpInfo = info;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Could not send a verification code: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _reset() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      await ref.read(authControllerProvider.notifier).resetPassword(
            phone: _phoneController.text.trim(),
            otp: _otpController.text.trim(),
            newPassword: _passwordController.text,
          );
      if (!mounted) return;
      setState(() => _done = true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Could not reset your password: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _backToSignIn() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSizes.gapXl),
            children: [
              if (_done)
                ..._doneView(theme)
              else ...[
                Text(
                  'Reset your password',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSizes.gapSm),
                Text(
                  'Confirm your mobile number, then enter the code we send you to '
                  'choose a new password.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: AppSizes.gapXl),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  readOnly: _sent,
                  decoration: const InputDecoration(
                    labelText: AppStrings.phoneNumber,
                    hintText: '+919876543210',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: AuthValidators.phone,
                ),
                if (!_sent) ...[
                  const SizedBox(height: AppSizes.gapXl),
                  PrimaryButton(
                    label: 'Send verification code',
                    loading: _sending,
                    onPressed: _sendCode,
                  ),
                ] else ...[
                  const SizedBox(height: AppSizes.gapLg),
                  _otpNotice(theme),
                  const SizedBox(height: AppSizes.gapLg),
                  TextFormField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    maxLength: 8,
                    decoration: const InputDecoration(
                      labelText: 'Verification code',
                      prefixIcon: Icon(Icons.sms_outlined),
                      counterText: '',
                    ),
                    validator: AuthValidators.otp,
                  ),
                  const SizedBox(height: AppSizes.gapLg),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscure,
                    decoration: InputDecoration(
                      labelText: 'New password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    validator: AuthValidators.password,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _sending ? null : _sendCode,
                      child: const Text('Resend code'),
                    ),
                  ),
                  const SizedBox(height: AppSizes.gapSm),
                  PrimaryButton(
                    label: 'Reset password',
                    loading: _submitting,
                    onPressed: _reset,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: AppSizes.gapMd),
                  Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _doneView(ThemeData theme) => [
        const SizedBox(height: AppSizes.gapXl),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.check_circle_outline, color: theme.colorScheme.primary),
                  const SizedBox(width: AppSizes.gapSm),
                  Text('Password updated', style: theme.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: AppSizes.gapSm),
              Text(
                'Your password has been changed. Sign in with your new password.',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSizes.gapXl),
        PrimaryButton(
          label: 'Back to sign in',
          onPressed: _backToSignIn,
        ),
      ];

  Widget _otpNotice(ThemeData theme) {
    final info = _otpInfo;
    final devCode = info?.devCode;
    final String message;
    if (info != null && info.delivered) {
      message = info.detail.isNotEmpty
          ? info.detail
          : 'We sent a verification code to your email.';
    } else if (devCode != null && devCode.isNotEmpty) {
      message = 'Development build — no message was sent. Your code is $devCode.';
    } else {
      message = info?.detail.isNotEmpty == true
          ? info!.detail
          : 'Enter the code to verify your number.';
    }
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: theme.colorScheme.primary),
          const SizedBox(width: AppSizes.gapSm),
          Expanded(child: Text(message, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

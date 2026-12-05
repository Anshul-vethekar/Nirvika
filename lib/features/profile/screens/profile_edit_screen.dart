import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/primary_button.dart';
import '../../authentication/providers/auth_providers.dart';

/// Edits the profile through `PATCH /users/me`. Phone number is immutable in this build.
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _locale;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).user;
    _name = TextEditingController(text: user?.fullName ?? '');
    _email = TextEditingController(text: user?.email ?? '');
    _locale = TextEditingController(text: user?.locale ?? 'en');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _locale.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final user = await ref.read(authRepositoryProvider).updateProfile(
            fullName: _name.text.trim(),
            email: _email.text.trim().isEmpty ? null : _email.text.trim(),
            locale: _locale.text.trim().isEmpty ? 'en' : _locale.text.trim(),
          );
      ref.read(authControllerProvider.notifier).updateUser(user);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Profile updated.')));
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = ref.watch(authControllerProvider).user?.phone ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSizes.gutter),
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter your full name' : null,
              ),
              const SizedBox(height: AppSizes.gapLg),
              TextFormField(
                initialValue: phone,
                enabled: false,
                decoration: const InputDecoration(
                  labelText: 'Mobile number',
                  prefixIcon: Icon(Icons.phone_outlined),
                  helperText: 'The registered number cannot be changed here.',
                ),
              ),
              const SizedBox(height: AppSizes.gapLg),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (value.isEmpty) return null;
                  return value.contains('@') ? null : 'Enter a valid email';
                },
              ),
              const SizedBox(height: AppSizes.gapLg),
              TextFormField(
                controller: _locale,
                decoration: const InputDecoration(
                  labelText: 'Locale',
                  hintText: 'en',
                  prefixIcon: Icon(Icons.language),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSizes.gapMd),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: AppSizes.gapXl),
              PrimaryButton(label: 'Save changes', loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

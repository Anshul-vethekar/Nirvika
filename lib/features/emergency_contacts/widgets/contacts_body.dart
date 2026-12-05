import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/contact.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../providers/contact_providers.dart';

/// Full emergency-contact manager: list, add, edit, delete, reorder and test.
/// Shared by onboarding (embedded) and the standalone contacts screen.
class ContactsManager extends ConsumerWidget {
  const ContactsManager({super.key});

  Future<void> _openForm(BuildContext context, WidgetRef ref, {EmergencyContact? existing}) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _ContactFormDialog(existing: existing),
    );
    if (result == true) ref.invalidate(contactsProvider);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, EmergencyContact contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove contact?'),
        content: Text('${contact.name} will no longer receive alerts.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(contactRepositoryProvider).delete(contact.id);
      ref.invalidate(contactsProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _test(BuildContext context, WidgetRef ref, EmergencyContact contact) async {
    try {
      final result = await ref.read(contactRepositoryProvider).test(contact.id);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Configuration test'),
          content: Text(result.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _reorder(WidgetRef ref, List<EmergencyContact> contacts, int oldIndex, int newIndex) async {
    final ids = contacts.map((c) => c.id).toList();
    final moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    try {
      await ref.read(contactRepositoryProvider).reorder(ids);
      ref.invalidate(contactsProvider);
    } on ApiException {
      ref.invalidate(contactsProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider);
    return contacts.when(
      loading: () => const LoadingView(message: 'Loading contacts…'),
      error: (e, _) => ErrorView(
        message: e is ApiException ? e.message : '$e',
        onRetry: () => ref.invalidate(contactsProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return EmptyState(
            icon: Icons.contact_phone_outlined,
            title: 'No emergency contacts yet',
            message: 'Add at least one trusted person who should be alerted.',
            actionLabel: 'Add contact',
            onAction: () => _openForm(context, ref),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              onReorder: (oldIndex, newIndex) {
                if (newIndex > oldIndex) newIndex -= 1;
                _reorder(ref, list, oldIndex, newIndex);
              },
              itemBuilder: (context, index) {
                final contact = list[index];
                return Padding(
                  key: ValueKey(contact.id),
                  padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
                  child: AppCard(
                    child: Row(
                      children: [
                        CircleAvatar(
                          child: Text('${contact.priority}'),
                        ),
                        const SizedBox(width: AppSizes.gapMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(contact.name,
                                  style: Theme.of(context).textTheme.titleSmall),
                              const SizedBox(height: 2),
                              Text(contact.phone,
                                  style: Theme.of(context).textTheme.bodySmall),
                              if (contact.relationship != null)
                                Text(contact.relationship!,
                                    style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            switch (value) {
                              case 'edit':
                                _openForm(context, ref, existing: contact);
                                break;
                              case 'test':
                                _test(context, ref, contact);
                                break;
                              case 'delete':
                                _delete(context, ref, contact);
                                break;
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(value: 'test', child: Text('Test configuration')),
                            PopupMenuItem(value: 'delete', child: Text('Remove')),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSizes.gapSm),
            OutlinedButton.icon(
              onPressed: () => _openForm(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Add contact'),
            ),
          ],
        );
      },
    );
  }
}

class _ContactFormDialog extends ConsumerStatefulWidget {
  const _ContactFormDialog({this.existing});

  final EmergencyContact? existing;

  @override
  ConsumerState<_ContactFormDialog> createState() => _ContactFormDialogState();
}

class _ContactFormDialogState extends ConsumerState<_ContactFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _phone =
      TextEditingController(text: widget.existing?.phone ?? '');
  late final TextEditingController _email =
      TextEditingController(text: widget.existing?.email ?? '');
  late final TextEditingController _relationship =
      TextEditingController(text: widget.existing?.relationship ?? '');
  late bool _notifyBySms = widget.existing?.notifyBySms ?? true;
  late bool _notifyByPush = widget.existing?.notifyByPush ?? false;
  late bool _canAcknowledge = widget.existing?.canAcknowledge ?? false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _relationship.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final contact = EmergencyContact(
      id: widget.existing?.id ?? '',
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim().isEmpty ? null : _email.text.trim(),
      relationship: _relationship.text.trim().isEmpty ? null : _relationship.text.trim(),
      priority: widget.existing?.priority ?? 0,
      notifyBySms: _notifyBySms,
      notifyByPush: _notifyByPush,
      canAcknowledge: _canAcknowledge,
    );
    try {
      final repo = ref.read(contactRepositoryProvider);
      if (widget.existing == null) {
        await repo.create(contact);
      } else {
        await repo.update(contact);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add contact' : 'Edit contact'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => (v?.trim().isEmpty ?? true) ? 'Enter a name' : null,
              ),
              const SizedBox(height: AppSizes.gapMd),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile number',
                  hintText: '+919876543210',
                ),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (!RegExp(r'^\+?[1-9]\d{6,14}$').hasMatch(value)) {
                    return 'Include country code, e.g. +919876543210';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSizes.gapMd),
              TextFormField(
                controller: _email,
                decoration: const InputDecoration(labelText: 'Email (optional)'),
              ),
              const SizedBox(height: AppSizes.gapMd),
              TextFormField(
                controller: _relationship,
                decoration: const InputDecoration(labelText: 'Relationship (optional)'),
              ),
              const SizedBox(height: AppSizes.gapSm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notify by SMS'),
                value: _notifyBySms,
                onChanged: (v) => setState(() => _notifyBySms = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notify by push'),
                value: _notifyByPush,
                onChanged: (v) => setState(() => _notifyByPush = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Can acknowledge alerts'),
                value: _canAcknowledge,
                onChanged: (v) => setState(() => _canAcknowledge = v),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSizes.gapSm),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Save'),
        ),
      ],
    );
  }
}

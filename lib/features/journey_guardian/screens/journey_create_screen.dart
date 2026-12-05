import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/section_header.dart';
import '../../emergency_contacts/providers/contact_providers.dart';
import '../data/journey_repository.dart';
import '../providers/journey_providers.dart';

/// Creates a Journey Guardian session, optionally selecting trusted contacts to notify.
class JourneyCreateScreen extends ConsumerStatefulWidget {
  const JourneyCreateScreen({super.key});

  @override
  ConsumerState<JourneyCreateScreen> createState() => _JourneyCreateScreenState();
}

class _JourneyCreateScreenState extends ConsumerState<JourneyCreateScreen> {
  final _originLabel = TextEditingController();
  final _destLabel = TextEditingController();
  final _destLat = TextEditingController();
  final _destLng = TextEditingController();
  int _interval = 10;
  int? _etaMinutes;
  bool _saving = false;
  String? _error;
  final Set<String> _selectedContacts = {};

  static const List<int> _intervals = [5, 10, 15, 30];
  static const List<int> _etas = [15, 30, 60, 120];

  @override
  void dispose() {
    _originLabel.dispose();
    _destLabel.dispose();
    _destLat.dispose();
    _destLng.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final location = await ref.read(locationServiceProvider).getCurrentFix();
      final fix = location.fix;
      final journey = await ref.read(journeyRepositoryProvider).create(
            CreateJourneyRequest(
              originLabel: _originLabel.text.trim().isEmpty ? 'Current location' : _originLabel.text.trim(),
              originLat: fix?.latitude,
              originLng: fix?.longitude,
              destinationLabel:
                  _destLabel.text.trim().isEmpty ? null : _destLabel.text.trim(),
              destinationLat: double.tryParse(_destLat.text.trim()),
              destinationLng: double.tryParse(_destLng.text.trim()),
              expectedArrivalAt: _etaMinutes == null
                  ? null
                  : DateTime.now().add(Duration(minutes: _etaMinutes!)),
              checkInIntervalMinutes: _interval,
              trustedContactIds: _selectedContacts.toList(),
            ),
          );
      ref.invalidate(activeJourneysProvider);
      if (mounted) {
        context.pushReplacement(AppRoutes.journeyActive, extra: journey.id);
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('New journey')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSizes.gutter),
          children: [
            const SectionHeader(
              title: 'Where are you going?',
              subtitle: 'Contacts are notified if you miss a check-in',
            ),
            AppCard(
              child: Column(
                children: [
                  TextField(
                    controller: _originLabel,
                    decoration: const InputDecoration(
                      labelText: 'From (optional)',
                      hintText: 'Current location',
                      prefixIcon: Icon(Icons.trip_origin),
                    ),
                  ),
                  const SizedBox(height: AppSizes.gapMd),
                  TextField(
                    controller: _destLabel,
                    decoration: const InputDecoration(
                      labelText: 'Destination name',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                  const SizedBox(height: AppSizes.gapMd),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _destLat,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(labelText: 'Dest latitude'),
                        ),
                      ),
                      const SizedBox(width: AppSizes.gapMd),
                      Expanded(
                        child: TextField(
                          controller: _destLng,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(labelText: 'Dest longitude'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const SectionHeader(title: 'Check-in interval'),
            AppCard(
              child: Wrap(
                spacing: AppSizes.gapSm,
                children: [
                  for (final minutes in _intervals)
                    ChoiceChip(
                      label: Text('$minutes min'),
                      selected: _interval == minutes,
                      onSelected: (_) => setState(() => _interval = minutes),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const SectionHeader(title: 'Expected arrival (optional)'),
            AppCard(
              child: Wrap(
                spacing: AppSizes.gapSm,
                children: [
                  ChoiceChip(
                    label: const Text('None'),
                    selected: _etaMinutes == null,
                    onSelected: (_) => setState(() => _etaMinutes = null),
                  ),
                  for (final minutes in _etas)
                    ChoiceChip(
                      label: Text('in $minutes min'),
                      selected: _etaMinutes == minutes,
                      onSelected: (_) => setState(() => _etaMinutes = minutes),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSizes.gapLg),
            const SectionHeader(title: 'Trusted contacts'),
            contacts.when(
              loading: () => const AppCard(child: LinearProgressIndicator()),
              error: (e, _) => AppCard(child: Text('Could not load contacts: $e')),
              data: (list) {
                if (list.isEmpty) {
                  return AppCard(
                    child: Text(
                      'No emergency contacts yet. Add some so a missed check-in can be '
                      'escalated.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  );
                }
                return AppCard(
                  child: Column(
                    children: [
                      for (final contact in list)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(contact.name),
                          subtitle: Text(contact.phone),
                          value: _selectedContacts.contains(contact.id),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _selectedContacts.add(contact.id);
                            } else {
                              _selectedContacts.remove(contact.id);
                            }
                          }),
                        ),
                    ],
                  ),
                );
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSizes.gapLg),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: AppSizes.gapXl),
            PrimaryButton(
              label: 'Start journey',
              icon: Icons.play_arrow,
              loading: _saving,
              onPressed: _create,
            ),
            const SizedBox(height: AppSizes.gapXxl),
          ],
        ),
      ),
    );
  }
}

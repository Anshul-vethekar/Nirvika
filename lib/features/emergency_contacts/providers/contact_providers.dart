import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/contact.dart';
import '../../../core/providers/core_providers.dart';
import '../data/contact_repository.dart';

final contactRepositoryProvider =
    Provider<ContactRepository>((ref) => ContactRepository(ref.watch(apiClientProvider)));

/// The user's emergency contacts, ordered by priority.
final contactsProvider =
    FutureProvider.autoDispose<List<EmergencyContact>>((ref) async {
  return ref.watch(contactRepositoryProvider).list();
});

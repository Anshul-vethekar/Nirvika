import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/journey.dart';
import '../../../core/providers/core_providers.dart';
import '../data/journey_repository.dart';

final journeyRepositoryProvider =
    Provider<JourneyRepository>((ref) => JourneyRepository(ref.watch(apiClientProvider)));

final activeJourneysProvider =
    FutureProvider.autoDispose<List<Journey>>((ref) async {
  return ref.watch(journeyRepositoryProvider).active();
});

final journeyHistoryProvider =
    FutureProvider.autoDispose<List<Journey>>((ref) async {
  final page = await ref.watch(journeyRepositoryProvider).history(size: 50);
  return page.items;
});

/// A single journey plus its check-in history.
final journeyDetailProvider =
    FutureProvider.autoDispose.family<JourneyDetail, String>((ref, id) async {
  return ref.watch(journeyRepositoryProvider).detail(id);
});

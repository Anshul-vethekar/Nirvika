import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/emergency.dart';
import '../../../core/models/journey.dart';
import '../../emergency/providers/emergency_providers.dart';
import '../../journey_guardian/providers/journey_providers.dart';

/// Recent emergency incidents for the dashboard activity feed.
final recentIncidentsProvider =
    FutureProvider.autoDispose<List<Incident>>((ref) async {
  final page = await ref.watch(emergencyRepositoryProvider).history(size: 5);
  return page.items;
});

/// Recent journeys for the dashboard activity feed.
final recentJourneysProvider =
    FutureProvider.autoDispose<List<Journey>>((ref) async {
  final page = await ref.watch(journeyRepositoryProvider).history(size: 5);
  return page.items;
});

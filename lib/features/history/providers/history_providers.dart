import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/emergency.dart';
import '../../emergency/providers/emergency_providers.dart';

/// Full emergency incident history used by the History screen. This is a wider
/// page than the dashboard's [recentIncidentsProvider] feed.
final emergencyHistoryProvider =
    FutureProvider.autoDispose<List<Incident>>((ref) async {
  final page = await ref.watch(emergencyRepositoryProvider).history(size: 50);
  return page.items;
});

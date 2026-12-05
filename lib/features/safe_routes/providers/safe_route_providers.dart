import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/geo.dart';
import '../../../core/providers/core_providers.dart';
import '../data/safe_route_repository.dart';

final safeRouteRepositoryProvider =
    Provider<SafeRouteRepository>((ref) => SafeRouteRepository(ref.watch(apiClientProvider)));

/// Nearby safe places for the dashboard, using the current location fix. Returns an
/// empty list when there is no fix or the call fails — the UI labels it clearly.
final nearbySafePlacesProvider =
    FutureProvider.autoDispose<List<SafePlace>>((ref) async {
  final location = await ref.watch(locationServiceProvider).getCurrentFix();
  if (!location.hasFix) return const [];
  final fix = location.fix!;
  return ref.read(safeRouteRepositoryProvider).safePlaces(
        latitude: fix.latitude,
        longitude: fix.longitude,
      );
});

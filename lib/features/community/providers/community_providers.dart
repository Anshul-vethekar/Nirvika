import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/community.dart';
import '../../../core/providers/core_providers.dart';
import '../data/community_repository.dart';

final communityRepositoryProvider =
    Provider<CommunityRepository>((ref) => CommunityRepository(ref.watch(apiClientProvider)));

final reportCategoriesProvider =
    FutureProvider.autoDispose<List<ReportCategoryOption>>((ref) async {
  return ref.watch(communityRepositoryProvider).categories();
});

final myReportsProvider =
    FutureProvider.autoDispose<List<CommunityReport>>((ref) async {
  final page = await ref.watch(communityRepositoryProvider).mine(size: 50);
  return page.items;
});

/// Community safety markers within a bounding box around a point.
final safetyMapProvider = FutureProvider.autoDispose
    .family<List<CommunityMapMarker>, ({double lat, double lng})>((ref, center) async {
  const delta = 0.05;
  return ref.watch(communityRepositoryProvider).map(
        minLat: center.lat - delta,
        maxLat: center.lat + delta,
        minLng: center.lng - delta,
        maxLng: center.lng + delta,
      );
});

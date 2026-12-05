import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/evidence.dart';
import '../../../core/providers/core_providers.dart';
import '../data/evidence_repository.dart';

final evidenceRepositoryProvider =
    Provider<EvidenceRepository>((ref) => EvidenceRepository(ref.watch(apiClientProvider)));

final evidenceListProvider =
    FutureProvider.autoDispose<List<EvidenceItem>>((ref) async {
  final page = await ref.watch(evidenceRepositoryProvider).list(size: 100);
  return page.items;
});

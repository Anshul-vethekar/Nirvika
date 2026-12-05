import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/models/evidence.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../providers/evidence_providers.dart';

/// The evidence vault: recordings raised during incidents, grouped by incident.
///
/// Downloads go to an app-private temp file so the auth token never leaks into a
/// URL. Playback is only offered for audio; other types are download-only.
class EvidenceScreen extends ConsumerStatefulWidget {
  const EvidenceScreen({super.key});

  @override
  ConsumerState<EvidenceScreen> createState() => _EvidenceScreenState();
}

class _EvidenceScreenState extends ConsumerState<EvidenceScreen> {
  final AudioPlayer _player = AudioPlayer();
  final Map<String, String> _localPaths = {};
  String? _busyId;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _download(EvidenceItem item) async {
    setState(() => _busyId = item.id);
    try {
      final path = await ref.read(evidenceRepositoryProvider).download(item.id);
      if (!mounted) return;
      setState(() => _localPaths[item.id] = path);
      _snack('Saved a local copy for playback. It stays on this device only.');
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _play(EvidenceItem item) async {
    setState(() => _busyId = item.id);
    try {
      final path = _localPaths[item.id] ??
          await ref.read(evidenceRepositoryProvider).download(item.id);
      if (!mounted) return;
      setState(() => _localPaths[item.id] = path);
      await _player.stop();
      await _player.play(DeviceFileSource(path));
      _snack('Playing downloaded audio. If you hear nothing, the file may be empty.');
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _delete(EvidenceItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete evidence?'),
        content: const Text(
          'This permanently removes the item from the vault. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busyId = item.id);
    try {
      await ref.read(evidenceRepositoryProvider).delete(item.id);
      final local = _localPaths.remove(item.id);
      if (local != null) {
        await ref.read(evidenceRepositoryProvider).deleteLocalCopy(local);
      }
      ref.invalidate(evidenceListProvider);
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final evidence = ref.watch(evidenceListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Evidence vault')),
      body: SafeArea(
        child: evidence.when(
          loading: () => const LoadingView(message: 'Loading evidence…'),
          error: (e, _) => ErrorView(
            message: '$e',
            onRetry: () => ref.invalidate(evidenceListProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const EmptyState(
                icon: Icons.folder_open_outlined,
                title: 'Vault is empty',
                message:
                    'Audio, video and photo evidence captured during incidents will '
                    'appear here once uploaded.',
              );
            }
            final groups = _groupByIncident(list);
            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(evidenceListProvider),
              child: ListView(
                padding: const EdgeInsets.all(AppSizes.gutter),
                children: [
                  const SectionHeader(
                    title: 'Recordings',
                    subtitle: 'Encrypted items tied to your incidents',
                  ),
                  for (final entry in groups.entries) ...[
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppSizes.gapSm,
                        bottom: AppSizes.gapSm,
                      ),
                      child: Text(
                        entry.key == _unfiled
                            ? 'Not linked to an incident'
                            : 'Incident ${_short(entry.key)}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.7),
                            ),
                      ),
                    ),
                    for (final item in entry.value)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSizes.gapMd),
                        child: _EvidenceTile(
                          item: item,
                          busy: _busyId == item.id,
                          downloaded: _localPaths.containsKey(item.id),
                          onDownload: () => _download(item),
                          onPlay: item.type == 'AUDIO' ? () => _play(item) : null,
                          onDelete: () => _delete(item),
                        ),
                      ),
                  ],
                  const SizedBox(height: AppSizes.gapXxl),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static const String _unfiled = '__unfiled__';

  static Map<String, List<EvidenceItem>> _groupByIncident(List<EvidenceItem> items) {
    final grouped = <String, List<EvidenceItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.incidentId ?? _unfiled, () => []).add(item);
    }
    return grouped;
  }

  static String _short(String id) => id.length <= 8 ? id : id.substring(0, 8);
}

class _EvidenceTile extends StatelessWidget {
  const _EvidenceTile({
    required this.item,
    required this.busy,
    required this.downloaded,
    required this.onDownload,
    required this.onDelete,
    this.onPlay,
  });

  final EvidenceItem item;
  final bool busy;
  final bool downloaded;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_icon(item.type), size: AppSizes.iconMd, color: theme.colorScheme.primary),
              const SizedBox(width: AppSizes.gapSm),
              Expanded(
                child: Text(item.type, style: theme.textTheme.titleSmall),
              ),
              StatusPill(
                label: item.uploadStatus,
                tone: _uploadTone(item.uploadStatus),
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: AppSizes.gapXs),
          Text(
            [
              if (item.capturedAt != null) item.capturedAt!,
              if (item.durationSeconds != null) '${item.durationSeconds}s',
              if (item.sizeBytes != null) _formatBytes(item.sizeBytes!),
            ].join(' • '),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSizes.gapSm),
          Row(
            children: [
              if (onPlay != null)
                TextButton.icon(
                  onPressed: busy ? null : onPlay,
                  icon: const Icon(Icons.play_arrow, size: AppSizes.iconSm),
                  label: const Text('Play'),
                ),
              TextButton.icon(
                onPressed: busy ? null : onDownload,
                icon: const Icon(Icons.download_outlined, size: AppSizes.iconSm),
                label: Text(downloaded ? 'Re-download' : 'Download'),
              ),
              const Spacer(),
              if (busy)
                const SizedBox(
                  width: AppSizes.iconSm,
                  height: AppSizes.iconSm,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete',
                ),
            ],
          ),
        ],
      ),
    );
  }

  static IconData _icon(String type) {
    switch (type) {
      case 'AUDIO':
        return Icons.mic_none;
      case 'VIDEO':
        return Icons.videocam_outlined;
      case 'PHOTO':
        return Icons.photo_outlined;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  /// Upload state is reported exactly as the backend names it. Only a genuine
  /// success reads as green.
  static PillTone _uploadTone(String status) {
    switch (status) {
      case 'UPLOADED':
      case 'COMPLETE':
      case 'COMPLETED':
        return PillTone.success;
      case 'FAILED':
        return PillTone.danger;
      case 'PENDING':
      case 'UPLOADING':
        return PillTone.warning;
      default:
        return PillTone.neutral;
    }
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

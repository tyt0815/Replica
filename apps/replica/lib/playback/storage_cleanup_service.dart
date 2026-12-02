import 'dart:io';

import '../core/replica_music_core.dart';
import '../models/library_models.dart';
import 'download_manager.dart';

class StorageCleanupService {
  StorageCleanupService({
    required this.core,
    required this.downloads,
    required this.activeTrackId,
  });

  final ReplicaMusicCoreBridge core;
  final DownloadManager downloads;
  final String? Function() activeTrackId;
  bool _running = false;

  Future<void> run({
    required String storageDir,
    required int unusedDays,
    required int maxGb,
    required Map<String, int> lastPlayed,
  }) async {
    if (_running || storageDir.isEmpty || (unusedDays <= 0 && maxGb <= 0)) {
      return;
    }
    _running = true;
    try {
      final entries = <({TrackItem track, int bytes, int lastPlayed})>[];
      for (final track in downloads.downloadedTracks) {
        var bytes = track.bytes;
        var last = lastPlayed[track.id] ?? 0;
        if ((bytes <= 0 || last <= 0) && track.filePath != null) {
          try {
            final stat = await File(track.filePath!).stat();
            if (bytes <= 0) bytes = stat.size;
            if (last <= 0) last = stat.modified.millisecondsSinceEpoch;
          } on FileSystemException {
            continue;
          }
        }
        entries.add((track: track, bytes: bytes, lastPlayed: last));
      }
      final cutoff = DateTime.now()
          .subtract(Duration(days: unusedDays))
          .millisecondsSinceEpoch;
      final selected = <String>{};
      var remainingBytes = 0;
      for (final entry in entries) {
        if (unusedDays > 0 &&
            entry.lastPlayed > 0 &&
            entry.lastPlayed < cutoff &&
            entry.track.id != activeTrackId()) {
          selected.add(entry.track.id);
        } else {
          remainingBytes += entry.bytes;
        }
      }
      if (maxGb > 0) {
        final limit = maxGb * 1024 * 1024 * 1024;
        entries.sort((a, b) => a.lastPlayed.compareTo(b.lastPlayed));
        for (final entry in entries) {
          if (remainingBytes <= limit) break;
          if (entry.track.id == activeTrackId() ||
              selected.contains(entry.track.id)) {
            continue;
          }
          selected.add(entry.track.id);
          remainingBytes -= entry.bytes;
        }
      }
      final ids = selected.toList();
      for (var offset = 0; offset < ids.length; offset += 50) {
        final batch = ids
            .skip(offset)
            .take(50)
            .where((id) => id != activeTrackId())
            .toList();
        if (batch.isEmpty) continue;
        final result = await core.invoke({
          'op': 'delete_downloaded_batch',
          'storage_dir': storageDir,
          'video_ids': batch,
        });
        for (final id
            in (result['deleted_ids'] as List? ?? const [])
                .whereType<String>()) {
          downloads.removeFromDownloadedIndex(id);
        }
      }
      if (ids.isNotEmpty) await downloads.refreshDownloadedTracks();
    } finally {
      _running = false;
    }
  }
}

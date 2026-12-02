import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/replica_music_core.dart';
import '../models/library_models.dart';
import '../core/backend_request.dart';
import 'download_scheduler.dart';
import 'library_repository.dart';

typedef StoragePermissionCheck = Future<bool> Function();

class DownloadManager {
  DownloadManager({
    required this.core,
    required this.getStorageDir,
    required this.ensureStoragePermission,
    this.getPreferredAudioFormat,
    this.onDownloadedListChanged,
    this.onDownloadingIdsChanged,
    this.onDownloadingTracksChanged,
    this.fileExistsOverride,
  });

  final ReplicaMusicCoreBridge core;
  final String Function() getStorageDir;
  final StoragePermissionCheck ensureStoragePermission;
  final String Function()? getPreferredAudioFormat;
  final VoidCallback? onDownloadedListChanged;
  final void Function(Set<String> trackIds)? onDownloadingIdsChanged;
  final void Function(List<TrackItem> tracks)? onDownloadingTracksChanged;
  final bool Function(String path)? fileExistsOverride;

  final library = LibraryRepository();
  final Set<String> _invalidated = {};
  final Map<String, String> _localArtPaths = {};
  final Map<String, Future<String?>> _inFlight = {};
  final Map<String, TrackItem> _inFlightTracks = {};
  final Map<String, int> _bulkRequestCounts = {};
  final Set<String> _prefetching = {};
  final ValueNotifier<Map<String, UpdateDownloadProgress>> downloadProgress =
      ValueNotifier<Map<String, UpdateDownloadProgress>>(const {});
  final _scheduler = DownloadScheduler();
  bool _disposed = false;
  Future<List<TrackItem>>? _refreshing;
  Timer? _progressTimer;
  Future<bool>? _pendingPermissionCheck;

  List<TrackItem> get downloadedTracks => library.downloads;

  List<TrackItem> get downloadingTracks =>
      List<TrackItem>.unmodifiable(_inFlightTracks.values);

  void _notifyDownloadingChanged() {
    if (_disposed) return;
    onDownloadingIdsChanged?.call(Set<String>.unmodifiable(_inFlight.keys));
    onDownloadingTracksChanged?.call(downloadingTracks);
    if (_inFlight.isEmpty) {
      _progressTimer?.cancel();
      _progressTimer = null;
      if (downloadProgress.value.isNotEmpty) {
        downloadProgress.value = const {};
      }
      return;
    }
    _pollProgressNow();
    _progressTimer ??= Timer.periodic(
      const Duration(milliseconds: 150),
      (_) => _pollProgressNow(),
    );
  }

  void _pollProgressNow() {
    if (_inFlight.isEmpty) {
      _progressTimer?.cancel();
      _progressTimer = null;
      if (downloadProgress.value.isNotEmpty) {
        downloadProgress.value = const {};
      }
      return;
    }
    final latest = core.readTrackDownloadProgress();
    final filtered = <String, UpdateDownloadProgress>{};
    for (final id in _inFlight.keys) {
      final entry = latest[id];
      if (entry != null) {
        filtered[id] = entry;
      }
    }
    final current = downloadProgress.value;
    var changed = filtered.length != current.length;
    if (!changed) {
      for (final entry in filtered.entries) {
        final prev = current[entry.key];
        if (prev == null ||
            prev.downloadedBytes != entry.value.downloadedBytes ||
            prev.totalBytes != entry.value.totalBytes) {
          changed = true;
          break;
        }
      }
    }
    if (changed) {
      downloadProgress.value = Map<String, UpdateDownloadProgress>.unmodifiable(
        filtered,
      );
    }
  }

  void dispose() {
    _disposed = true;
    _scheduler.dispose();
    _progressTimer?.cancel();
    _progressTimer = null;
    downloadProgress.dispose();
  }

  void removeFromDownloadedIndex(String videoId) {
    _invalidated.add(videoId);
    _localArtPaths.remove(videoId);
    library.remove(videoId);
  }

  void _retainBulk(String videoId) {
    _bulkRequestCounts[videoId] = (_bulkRequestCounts[videoId] ?? 0) + 1;
  }

  void _releaseBulk(String videoId) {
    final next = (_bulkRequestCounts[videoId] ?? 1) - 1;
    if (next <= 0) {
      _bulkRequestCounts.remove(videoId);
    } else {
      _bulkRequestCounts[videoId] = next;
    }
  }

  Future<bool> _checkPermissionDeduped() {
    final existing = _pendingPermissionCheck;
    if (existing != null) {
      return existing;
    }
    final future = ensureStoragePermission();
    _pendingPermissionCheck = future;
    future.whenComplete(() {
      if (identical(_pendingPermissionCheck, future)) {
        _pendingPermissionCheck = null;
      }
    });
    return future;
  }

  void updateDownloadedIndex(List<TrackItem> tracks) {
    library.replace(tracks);
    _invalidated.removeAll(tracks.map((track) => track.id));
  }

  Future<List<TrackItem>> refreshDownloadedTracks() {
    final existing = _refreshing;
    if (existing != null) return existing;
    final future = _refreshDownloadedTracks();
    _refreshing = future;
    future.whenComplete(() {
      if (identical(_refreshing, future)) _refreshing = null;
    });
    return future;
  }

  Future<List<TrackItem>> _refreshDownloadedTracks() async {
    final storageDir = getStorageDir();
    if (storageDir.isEmpty || !core.isNativeLoaded) {
      return downloadedTracks;
    }
    final revision = library.revision;
    try {
      final data = await core.invoke({
        'op': 'list_downloaded',
        'storage_dir': storageDir,
        'reconcile': true,
      });
      final rawList = (data['tracks'] as List<dynamic>?) ?? const [];
      final tracks = rawList
          .whereType<Map<String, dynamic>>()
          .map((item) => TrackItem.fromCoreJson(item, isDownloaded: true))
          .toList(growable: false);
      final artwork = <String, String>{
        for (final item in rawList.whereType<Map<String, dynamic>>())
          if (item['video_id'] is String && item['cover_path'] is String)
            item['video_id'] as String: item['cover_path'] as String,
      };
      if (_disposed) return downloadedTracks;
      _localArtPaths
        ..clear()
        ..addAll(artwork);
      library.replace(tracks, startedAt: revision);
      _invalidated.removeAll(library.downloads.map((track) => track.id));
      onDownloadedListChanged?.call();
      return downloadedTracks;
    } catch (_) {
      return downloadedTracks;
    }
  }

  String? resolveLocalPath(TrackItem track) {
    if (_invalidated.contains(track.id)) return null;
    final path = library[track.id]?.filePath ?? track.filePath;
    if (path == null ||
        path.isEmpty ||
        fileExistsOverride?.call(path) == false) {
      return null;
    }
    return path;
  }

  String? resolveLocalThumbnailPath(String videoId) => _localArtPaths[videoId];

  void cancelPlaybackDownload(String videoId) {
    if (videoId.isEmpty ||
        !_inFlight.containsKey(videoId) ||
        (_bulkRequestCounts[videoId] ?? 0) > 0) {
      return;
    }
    _inFlight.remove(videoId);
    _inFlightTracks.remove(videoId);
    _notifyDownloadingChanged();
    _scheduler.cancel(videoId);
  }

  Future<String?> ensureLocalFile(
    TrackItem track, {
    bool allowNetwork = true,
    bool highPriority = true,
    bool isBulk = false,
    DownloadPriority? priority,
  }) async {
    final existing = resolveLocalPath(track);
    if (existing != null) {
      if (fileExistsOverride != null || await File(existing).exists()) {
        return existing;
      }
      _invalidated.add(track.id);
      library.remove(track.id);
    }
    if (!allowNetwork) {
      return null;
    }
    if (isBulk) {
      _retainBulk(track.id);
    }
    if (_disposed) return null;
    final inFlight = _inFlight[track.id];
    if (inFlight != null) {
      if (highPriority) {
        _scheduler.promote(track.id);
      }
      try {
        return await inFlight;
      } finally {
        if (isBulk) {
          _releaseBulk(track.id);
        }
      }
    }
    final future = _scheduler.schedule(
      track.id,
      priority ??
          (highPriority ? DownloadPriority.playback : DownloadPriority.manual),
      (token) => _downloadTrackInternal(track, token: token),
    );
    _inFlight[track.id] = future;
    _inFlightTracks[track.id] = track;
    _notifyDownloadingChanged();
    try {
      return await future;
    } finally {
      if (isBulk) {
        _releaseBulk(track.id);
      }
      if (identical(_inFlight[track.id], future)) {
        _inFlight.remove(track.id);
        _inFlightTracks.remove(track.id);
        _notifyDownloadingChanged();
      }
    }
  }

  Future<String?> _downloadTrackInternal(
    TrackItem track, {
    required BackendRequestToken token,
  }) async {
    final storageDir = getStorageDir();
    if (storageDir.isEmpty) {
      throw Exception('저장소 경로가 준비되지 않았습니다.');
    }
    final granted = await _checkPermissionDeduped();
    if (!granted) {
      return null;
    }
    token.check();
    final rawFormat = getPreferredAudioFormat?.call().trim().toLowerCase();
    final format = rawFormat == 'm4a' ? 'm4a' : 'opus';
    final data = await core.invokeRequest({
      'op': 'download_track',
      'track': track.toCoreJson(),
      'storage_dir': storageDir,
      'format': format,
    }, token);
    token.check();
    if (_disposed) return null;
    final downloaded =
        (data['downloaded'] as Map<String, dynamic>?) ?? const {};
    final filePath = downloaded['file_path'] as String?;
    final bytes = (downloaded['bytes'] as num?)?.toInt();
    if (filePath != null && filePath.isNotEmpty) {
      _invalidated.remove(track.id);
      library.put(
        track.copyWith(filePath: filePath, bytes: bytes, isDownloaded: true),
      );
      onDownloadedListChanged?.call();
    }
    return filePath;
  }

  Future<void> invalidateLocalFile(String videoId) async {
    _invalidated.add(videoId);
    library.remove(videoId);
    final storageDir = getStorageDir();
    if (storageDir.isEmpty || !core.isNativeLoaded) {
      return;
    }
    try {
      await core.invoke({
        'op': 'delete_downloaded',
        'video_id': videoId,
        'storage_dir': storageDir,
      });
      await refreshDownloadedTracks();
    } catch (_) {}
  }

  void prefetchTrack(TrackItem track) {
    if (resolveLocalPath(track) != null ||
        _inFlight.containsKey(track.id) ||
        _prefetching.contains(track.id)) {
      return;
    }
    final storageDir = getStorageDir();
    if (storageDir.isEmpty || !core.isNativeLoaded) {
      return;
    }
    _prefetching.add(track.id);
    unawaited(() async {
      try {
        await ensureLocalFile(
          track,
          allowNetwork: true,
          highPriority: false,
          priority: DownloadPriority.prefetch,
        );
      } catch (_) {
      } finally {
        _prefetching.remove(track.id);
      }
    }());
  }

  void promoteTrackDownload(String videoId) {
    _scheduler.promote(videoId);
  }

  void cancelDownload(String videoId) {
    _inFlight.remove(videoId);
    _inFlightTracks.remove(videoId);
    _notifyDownloadingChanged();
    _scheduler.cancel(videoId);
  }
}

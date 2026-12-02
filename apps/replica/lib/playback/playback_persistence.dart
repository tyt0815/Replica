import 'dart:async';
import 'dart:io';

import '../models/library_models.dart';
import '../core/json_storage.dart';

class PersistedPlaybackState {
  const PersistedPlaybackState({
    required this.queue,
    required this.queueIndex,
    required this.positionMs,
  });

  final List<TrackItem> queue;
  final int queueIndex;
  final int positionMs;

  TrackItem? get currentTrack =>
      queueIndex >= 0 && queueIndex < queue.length ? queue[queueIndex] : null;
}

class PlaybackPersistence {
  PlaybackPersistence({required this.getDataDir, JsonFileStore? store})
    : _store = store ?? JsonFileStore();

  final String Function() getDataDir;
  Timer? _saveTimer;
  final JsonFileStore _store;

  File? _file() {
    final dir = getDataDir();
    if (dir.isEmpty) {
      return null;
    }
    return File('$dir${Platform.pathSeparator}playback_state.json');
  }

  Future<PersistedPlaybackState?> load() async {
    final file = _file();
    if (file == null) {
      return null;
    }
    try {
      final raw = await _store.read(file);
      if (raw is! Map<String, dynamic>) {
        return null;
      }
      final rawQueue = (raw['queue'] as List<dynamic>?) ?? const [];
      final queue = rawQueue
          .whereType<Map<String, dynamic>>()
          .map(TrackItem.fromCoreJson)
          .where((t) => t.id.isNotEmpty)
          .toList(growable: false);
      if (queue.isEmpty) {
        return null;
      }
      final index = ((raw['queue_index'] as num?)?.toInt() ?? 0).clamp(
        0,
        queue.length - 1,
      );
      final positionMs = ((raw['position_ms'] as num?)?.toInt() ?? 0).clamp(
        0,
        86400000,
      );
      return PersistedPlaybackState(
        queue: queue,
        queueIndex: index,
        positionMs: positionMs,
      );
    } catch (_) {
      return null;
    }
  }

  void scheduleSave(PersistedPlaybackState state) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 1200), () {
      unawaited(saveNow(state));
    });
  }

  Future<void> saveNow(PersistedPlaybackState state) {
    _saveTimer?.cancel();
    final file = _file();
    if (file == null || state.queue.isEmpty) {
      return Future<void>.value();
    }
    final payload = {
      'queue': state.queue.map((t) => t.toCoreJson()).toList(),
      'queue_index': state.queueIndex,
      'position_ms': state.positionMs,
    };
    return _store.write(file, payload).catchError((Object _) {});
  }

  void dispose() {
    _saveTimer?.cancel();
  }
}

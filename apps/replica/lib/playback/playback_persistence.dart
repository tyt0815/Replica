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
  PersistedPlaybackState? _pending;
  PersistedPlaybackState? _savedState;
  String? _savedPath;
  String? _queueRevision;
  Future<void> _writes = Future<void>.value();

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
      Map<String, dynamic>? cursor;
      try {
        final value = await _store.read(
          File(
            '${file.parent.path}${Platform.pathSeparator}playback_position.json',
          ),
        );
        if (value is Map<String, dynamic> &&
            value['queue_revision'] == raw['queue_revision'] &&
            raw['queue_revision'] != null) {
          cursor = value;
        }
      } on FileSystemException {
        cursor = null;
      } on FormatException {
        cursor = null;
      }
      return PersistedPlaybackState(
        queue: queue,
        queueIndex: ((cursor?['queue_index'] as num?)?.toInt() ?? index).clamp(
          0,
          queue.length - 1,
        ),
        positionMs: ((cursor?['position_ms'] as num?)?.toInt() ?? positionMs)
            .clamp(0, 86400000),
      );
    } catch (_) {
      return null;
    }
  }

  void scheduleSave(PersistedPlaybackState state) {
    _pending = state;
    _saveTimer ??= Timer(const Duration(milliseconds: 1200), () {
      _saveTimer = null;
      final latest = _pending;
      if (latest != null) unawaited(saveNow(latest));
    });
  }

  Future<void> saveNow(PersistedPlaybackState state) {
    _saveTimer?.cancel();
    _saveTimer = null;
    _pending = null;
    final file = _file();
    if (file == null || state.queue.isEmpty) {
      return Future<void>.value();
    }
    final result = _writes.then((_) async {
      final previous = _savedState;
      if (previous == null ||
          _savedPath != file.path ||
          !identical(previous.queue, state.queue)) {
        final revision = DateTime.now().microsecondsSinceEpoch.toString();
        await _store.write(file, {
          'queue': state.queue.map((t) => t.toCoreJson()).toList(),
          'queue_index': state.queueIndex,
          'position_ms': state.positionMs,
          'queue_revision': revision,
        });
        _savedPath = file.path;
        _queueRevision = revision;
      } else if (previous.queueIndex != state.queueIndex ||
          previous.positionMs != state.positionMs) {
        await _store.write(
          File(
            '${file.parent.path}${Platform.pathSeparator}playback_position.json',
          ),
          {
            'queue_revision': _queueRevision,
            'queue_index': state.queueIndex,
            'position_ms': state.positionMs,
          },
        );
      }
      _savedState = state;
    });
    _writes = result.catchError((Object _) {});
    return _writes;
  }

  void dispose() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final latest = _pending;
    if (latest != null) unawaited(saveNow(latest));
  }
}

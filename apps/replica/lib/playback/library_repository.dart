import '../models/library_models.dart';

class LibraryRepository {
  final Map<String, TrackItem> _downloads = {};
  List<TrackItem>? _snapshot;
  int _revision = 0;
  int _bytes = 0;
  final Map<String, int> _changes = {};

  int get revision => _revision;
  int get count => _downloads.length;
  int get totalBytes => _bytes;
  TrackItem? operator [](String id) => _downloads[id];
  List<TrackItem> get downloads =>
      _snapshot ??= List.unmodifiable(_downloads.values);

  void replace(Iterable<TrackItem> tracks, {int? startedAt}) {
    final next = {for (final track in tracks) track.id: track};
    if (startedAt != null) {
      for (final entry in _changes.entries) {
        if (entry.value <= startedAt) continue;
        final current = _downloads[entry.key];
        if (current == null) {
          next.remove(entry.key);
        } else {
          next[entry.key] = current;
        }
      }
    }
    _downloads
      ..clear()
      ..addAll(next);
    _bytes = _downloads.values.fold(0, (sum, track) => sum + track.bytes);
    _changes.clear();
    _changed();
  }

  void put(TrackItem track) {
    _bytes += track.bytes - (_downloads[track.id]?.bytes ?? 0);
    _downloads[track.id] = track;
    _changed();
    _changes[track.id] = _revision;
  }

  void remove(String id) {
    final previous = _downloads.remove(id);
    if (previous != null) {
      _bytes -= previous.bytes;
      _changed();
      _changes[id] = _revision;
    }
  }

  TrackItem resolve(TrackItem track) {
    final cached = _downloads[track.id];
    if (cached == null) {
      return track.isDownloaded ? track.copyWith(isDownloaded: false) : track;
    }
    if (track.isDownloaded &&
        track.filePath == cached.filePath &&
        track.bytes == cached.bytes) {
      return track;
    }
    return track.copyWith(
      filePath: cached.filePath,
      bytes: cached.bytes,
      isDownloaded: true,
    );
  }

  void _changed() {
    _snapshot = null;
    _revision++;
  }
}

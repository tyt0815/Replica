import '../core/backend_request_scope.dart';
import '../models/library_models.dart';

class PlaylistRepository {
  PlaylistRepository(this.requests);

  final BackendRequestScope requests;
  final Map<String, Object> _loads = {};

  Stream<List<TrackItem>> load(
    String id, {
    Map<String, dynamic>? session,
  }) async* {
    final key = Object();
    final previous = _loads[id];
    if (previous != null) requests.cancel(previous);
    _loads[id] = key;
    final tracks = <TrackItem>[];
    final cursors = <String>{};
    String? continuation;
    try {
      do {
        final page = await requests.run(key, {
          'op': 'playlist_tracks',
          'playlist_id': id,
          'session': ?session,
          'continuation': ?continuation,
        });
        tracks.addAll(
          (page['tracks'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(TrackItem.fromCoreJson),
        );
        yield List.unmodifiable(tracks);
        continuation = page['continuation'] as String?;
        if (continuation != null &&
            continuation.isNotEmpty &&
            !cursors.add(continuation)) {
          throw StateError('재생목록 페이지가 반복되었습니다.');
        }
      } while (continuation != null && continuation.isNotEmpty);
    } finally {
      requests.cancel(key);
      if (identical(_loads[id], key)) _loads.remove(id);
    }
  }
}

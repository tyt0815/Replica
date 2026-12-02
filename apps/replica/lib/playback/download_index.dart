import '../models/library_models.dart';

class DownloadIndex {
  DownloadIndex(Iterable<TrackItem> tracks)
    : _tracks = {for (final track in tracks) track.id: track};

  final Map<String, TrackItem> _tracks;

  TrackItem merge(TrackItem track, {bool removeMissing = true}) {
    final cached = _tracks[track.id];
    if (cached == null) {
      return removeMissing && track.isDownloaded
          ? track.copyWith(isDownloaded: false)
          : track;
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

  List<TrackItem> mergeTracks(
    List<TrackItem> tracks, {
    bool removeMissing = true,
  }) {
    List<TrackItem>? updated;
    for (var i = 0; i < tracks.length; i++) {
      final track = merge(tracks[i], removeMissing: removeMissing);
      if (!identical(track, tracks[i])) {
        updated ??= List.of(tracks);
        updated[i] = track;
      }
    }
    return updated ?? tracks;
  }

  List<PlaylistItem> mergePlaylists(List<PlaylistItem> playlists) {
    List<PlaylistItem>? updated;
    for (var i = 0; i < playlists.length; i++) {
      final playlist = playlists[i];
      final tracks = mergeTracks(playlist.tracks);
      if (!identical(tracks, playlist.tracks)) {
        updated ??= List.of(playlists);
        updated[i] = playlist.copyWith(tracks: tracks);
      }
    }
    return updated ?? playlists;
  }
}

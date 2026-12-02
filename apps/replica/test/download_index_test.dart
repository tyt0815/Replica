import 'package:flutter_test/flutter_test.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/playback/download_index.dart';

void main() {
  test('Downloads update matching tracks and preserve unrelated objects', () {
    final first = TrackItem.fromCoreJson({'video_id': 'first'});
    final second = TrackItem.fromCoreJson({'video_id': 'second'});
    final tracks = [first, second];
    final cached = first.copyWith(
      filePath: 'first.opus',
      bytes: 1000,
      isDownloaded: true,
    );
    final index = DownloadIndex([cached]);
    final updated = index.mergeTracks(tracks);
    expect(updated, isNot(same(tracks)));
    expect(updated.first.filePath, 'first.opus');
    expect(updated.first.isDownloaded, isTrue);
    expect(updated.last, same(second));
    expect(index.mergeTracks(updated), same(updated));
    final removed = DownloadIndex([]).mergeTracks(updated);
    expect(removed.first.isDownloaded, isFalse);
    expect(removed.last, same(second));
    expect(
      DownloadIndex([]).mergeTracks(updated, removeMissing: false),
      same(updated),
    );
  });
}

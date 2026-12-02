import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/backend_request.dart';
import 'package:replica/core/backend_request_scope.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/playback/download_manager.dart';
import 'package:replica/playback/library_repository.dart';
import 'package:replica/playback/playlist_repository.dart';

import 'support/test_backend.dart';

void main() {
  test(
    'Cancelling a download prevents late completion from updating the library',
    () async {
      final response = Completer<Map<String, dynamic>>();
      final backend = TestBackend((_) => response.future);
      final manager = DownloadManager(
        core: backend,
        getStorageDir: () => 'storage',
        ensureStoragePermission: () async => true,
      );
      addTearDown(manager.dispose);
      final result = manager.ensureLocalFile(
        TrackItem.fromCoreJson({'video_id': 'cancelled'}),
      );
      await Future<void>.delayed(Duration.zero);
      manager.cancelDownload('cancelled');
      expect(await result, isNull);
      expect(backend.tokens.single.isCancelled, isTrue);
      response.complete({
        'downloaded': {'file_path': 'late.opus', 'bytes': 99},
      });
      await Future<void>.delayed(Duration.zero);
      expect(manager.library['cancelled'], isNull);
    },
  );

  test('Replacing a request cancels only the old owner', () async {
    final old = Completer<Map<String, dynamic>>();
    final next = Completer<Map<String, dynamic>>();
    final backend = TestBackend(
      (r) => r['query'] == 'old' ? old.future : next.future,
    );
    final scope = BackendRequestScope(backend);
    final first = scope.run('search', {'query': 'old'});
    final firstCheck = expectLater(
      first,
      throwsA(isA<BackendRequestCancelled>()),
    );
    final second = scope.run('search', {'query': 'new'});
    expect(backend.tokens.first.isCancelled, isTrue);
    old.complete({});
    await firstCheck;
    expect(backend.tokens.last.isCancelled, isFalse);
    next.complete({'value': 'new'});
    expect(await second, {'value': 'new'});
    scope.cancelAll();
  });

  test('Playlist pages are visible before the final page arrives', () async {
    final last = Completer<Map<String, dynamic>>();
    final backend = TestBackend(
      (request) async => request['continuation'] == null
          ? {
              'tracks': [
                {'video_id': 'first'},
              ],
              'continuation': 'next',
            }
          : last.future,
    );
    final scope = BackendRequestScope(backend);
    final pages = <List<TrackItem>>[];
    final done = PlaylistRepository(scope).load('playlist').forEach(pages.add);
    await Future<void>.delayed(Duration.zero);
    expect(pages.single.single.id, 'first');
    last.complete({
      'tracks': [
        {'video_id': 'second'},
      ],
    });
    await done;
    expect(pages.last.map((track) => track.id), ['first', 'second']);
    scope.cancelAll();
  });

  test('Repeated playlist continuations stop instead of looping', () async {
    final backend = TestBackend(
      (_) async => {'tracks': [], 'continuation': 'same'},
    );
    final scope = BackendRequestScope(backend);
    await expectLater(
      PlaylistRepository(scope).load('playlist').drain<void>(),
      throwsStateError,
    );
    expect(backend.requests, hasLength(2));
  });

  test(
    'An old library scan cannot erase downloads completed during the scan',
    () async {
      final scan = Completer<Map<String, dynamic>>();
      final backend = TestBackend(
        (request) async => request['op'] == 'list_downloaded'
            ? scan.future
            : {
                'downloaded': {'file_path': 'new.opus', 'bytes': 42},
              },
      );
      final manager = DownloadManager(
        core: backend,
        getStorageDir: () => 'storage',
        ensureStoragePermission: () async => true,
      );
      addTearDown(manager.dispose);
      final first = manager.refreshDownloadedTracks();
      expect(manager.refreshDownloadedTracks(), same(first));
      final track = TrackItem.fromCoreJson({'video_id': 'new'});
      expect(await manager.ensureLocalFile(track), 'new.opus');
      scan.complete({'tracks': []});
      await first;
      expect(manager.library['new']!.filePath, 'new.opus');
      expect(manager.library.totalBytes, 42);
      expect(
        backend.requests.where((r) => r['op'] == 'list_downloaded'),
        hasLength(1),
      );
    },
  );

  test('Library snapshots are reused until an indexed track changes', () {
    final library = LibraryRepository();
    final track = TrackItem.fromCoreJson({'video_id': 'one'})
        .copyWith(filePath: 'one.opus', bytes: 10, isDownloaded: true);
    library.put(track);
    final snapshot = library.downloads;
    expect(library.downloads, same(snapshot));
    expect(
      library.resolve(TrackItem.fromCoreJson({'video_id': 'one'})).isDownloaded,
      isTrue,
    );
    library.remove('one');
    expect(library.totalBytes, 0);
    expect(library.downloads, isEmpty);
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/json_storage.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/playback/playback_persistence.dart';

class _Store extends JsonFileStore {
  final files = <String, Object>{};
  final writes = <String>[];

  @override
  Future<Object?> read(File file) async {
    if (!files.containsKey(file.path)) throw const FileSystemException();
    return files[file.path];
  }

  @override
  Future<void> write(File file, Object data) async {
    files[file.path] = data;
    writes.add(file.uri.pathSegments.last);
  }
}

void main() {
  test(
    'Duplicate flushes skip writes only within the same directory',
    () async {
      final store = _Store();
      var dir = 'first';
      final persistence = PlaybackPersistence(
        getDataDir: () => dir,
        store: store,
      );
      addTearDown(persistence.dispose);
      final state = PersistedPlaybackState(
        queue: [
          TrackItem.fromCoreJson({'video_id': 'one'}),
        ],
        queueIndex: 0,
        positionMs: 1000,
      );
      await Future.wait([
        persistence.saveNow(state),
        persistence.saveNow(state),
      ]);
      expect(store.writes, ['playback_state.json']);
      dir = 'second';
      await persistence.saveNow(state);
      expect(store.writes, ['playback_state.json', 'playback_state.json']);
      expect((await persistence.load())?.positionMs, 1000);
    },
  );

  testWidgets(
    'Continuous position events are saved without rewriting the queue',
    (tester) async {
      final store = _Store();
      final persistence = PlaybackPersistence(
        getDataDir: () => 'playback-test',
        store: store,
      );
      addTearDown(persistence.dispose);
      final queue = [
        TrackItem.fromCoreJson({'video_id': 'one'}),
      ];
      for (var i = 1; i <= 12; i++) {
        persistence.scheduleSave(
          PersistedPlaybackState(
            queue: queue,
            queueIndex: 0,
            positionMs: i * 200,
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(
        store.writes.where((path) => path == 'playback_state.json'),
        hasLength(1),
      );
      expect(
        store.writes.where((path) => path == 'playback_position.json'),
        hasLength(1),
      );
      final restored = await persistence.load();
      expect(restored!.positionMs, 2400);
    },
  );

  test(
    'A cursor from another queue cannot overwrite the restored position',
    () async {
      final store = _Store();
      final state = File(
        'playback-test${Platform.pathSeparator}playback_state.json',
      );
      final cursor = File(
        'playback-test${Platform.pathSeparator}playback_position.json',
      );
      store.files[state.path] = {
        'queue': [
          {'video_id': 'one'},
        ],
        'queue_revision': 'new',
        'position_ms': 100,
      };
      store.files[cursor.path] = {'queue_revision': 'old', 'position_ms': 9999};
      final persistence = PlaybackPersistence(
        getDataDir: () => 'playback-test',
        store: store,
      );
      addTearDown(persistence.dispose);
      expect((await persistence.load())!.positionMs, 100);
    },
  );
}

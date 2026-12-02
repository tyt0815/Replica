import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/json_storage.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/playback/playback_persistence.dart';

void main() {
  test('Failed encoding does not block a later snapshot', () async {
    final directory = await Directory.systemTemp.createTemp(
      'replica-json-error-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final store = JsonFileStore();
    final file = File('${directory.path}/state.json');
    await expectLater(store.write(file, Object()), throwsA(isA<Error>()));
    await store.write(file, {'revision': 1});
    expect(await store.read(file), {'revision': 1});
  });

  test('Large JSON survives background encoding and decoding', () async {
    final payload = {
      'tracks': [
        for (var i = 0; i < 3000; i++) {'video_id': '$i', 'title': '테스트 곡 $i'},
      ],
    };
    final encoded = await encodeJson(payload);
    expect(encoded.length, greaterThan(64 * 1024));
    expect(await decodeJson(encoded), payload);
  });

  test(
    'Queued writes and deletes retain the latest complete snapshot',
    () async {
      final directory = await Directory.systemTemp.createTemp('replica-json-');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/state.json');
      final store = JsonFileStore();
      await Future.wait([
        store.write(file, {
          'tracks': [for (var i = 0; i < 3000; i++) '$i'],
        }),
        store.delete(file),
        store.write(file, {'revision': 2}),
      ]);
      expect(await store.read(file), {'revision': 2});
      expect(await directory.list().length, 1);
      await expectLater(
        store.read(File('${directory.path}/missing.json')),
        throwsA(isA<FileSystemException>()),
      );
      await store.write(file, {'revision': 3});
      expect(await store.read(file), {'revision': 3});
    },
  );

  test('Playback state restores from the existing file format', () async {
    final directory = await Directory.systemTemp.createTemp(
      'replica-playback-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final persistence = PlaybackPersistence(getDataDir: () => directory.path);
    addTearDown(persistence.dispose);
    final queue = [
      TrackItem.fromCoreJson({'video_id': 'first', 'title': '첫 곡'}),
      TrackItem.fromCoreJson({'video_id': 'second', 'title': '다음 곡'}),
    ];
    await persistence.saveNow(
      PersistedPlaybackState(queue: queue, queueIndex: 1, positionMs: 12345),
    );
    final restored = await persistence.load();
    expect(restored?.currentTrack?.id, 'second');
    expect(restored?.positionMs, 12345);
    expect(restored?.queue.map((track) => track.id), ['first', 'second']);
  });
}

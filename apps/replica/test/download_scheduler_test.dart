import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/backend_request.dart';
import 'package:replica/playback/download_scheduler.dart';

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  test(
    'Background downloads reserve capacity for playback across playlists',
    () async {
      final scheduler = DownloadScheduler();
      addTearDown(scheduler.dispose);
      final started = <String>[];
      final gates = <String, Completer<String?>>{};
      Future<String?> enqueue(String id, DownloadPriority priority) =>
          scheduler.schedule(id, priority, (_) {
            started.add(id);
            return (gates[id] = Completer<String?>()).future;
          });
      final a = enqueue('playlist-a', DownloadPriority.manual);
      final b = enqueue('playlist-b', DownloadPriority.automatic);
      final c = enqueue('playlist-c', DownloadPriority.automatic);
      await flush();
      expect(started, ['playlist-a', 'playlist-b']);
      final playing = enqueue('playing', DownloadPriority.playback);
      await flush();
      expect(started, ['playlist-a', 'playlist-b', 'playing']);
      gates['playlist-a']!.complete('a.opus');
      await a;
      gates['playing']!.complete('playing.opus');
      await playing;
      await flush();
      expect(started.last, 'playlist-c');
      gates['playlist-b']!.complete('b.opus');
      gates['playlist-c']!.complete('c.opus');
      await Future.wait([b, c]);
    },
  );

  test('Promoting a queued task starts it before background work', () async {
    final scheduler = DownloadScheduler(maxConcurrent: 1, maxBackground: 1);
    addTearDown(scheduler.dispose);
    final first = Completer<String?>();
    final order = <String>[];
    final active = scheduler.schedule(
      'active',
      DownloadPriority.manual,
      (_) => first.future,
    );
    await flush();
    final slow = scheduler.schedule('slow', DownloadPriority.manual, (_) async {
      order.add('slow');
      return 'slow';
    });
    final next = scheduler.schedule('next', DownloadPriority.automatic, (
      _,
    ) async {
      order.add('next');
      return 'next';
    });
    scheduler.promote('next');
    first.complete('active');
    await Future.wait([active, slow, next]);
    expect(order, ['next', 'slow']);
  });

  test(
    'Cancellation of an old task does not cancel a new task with the same ID',
    () async {
      final scheduler = DownloadScheduler();
      addTearDown(scheduler.dispose);
      final oldGate = Completer<String?>();
      final newGate = Completer<String?>();
      BackendRequestToken? token;
      final old = scheduler.schedule('same', DownloadPriority.manual, (value) {
        token = value;
        return oldGate.future;
      });
      await flush();
      scheduler.cancel('same');
      expect(await old, isNull);
      expect(token!.isCancelled, isTrue);
      final replacement = scheduler.schedule(
        'same',
        DownloadPriority.playback,
        (_) => newGate.future,
      );
      await flush();
      oldGate.complete('stale');
      await flush();
      newGate.complete('new');
      expect(await replacement, 'new');
    },
  );
}

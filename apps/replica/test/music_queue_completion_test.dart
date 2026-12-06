import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/playback/download_manager.dart';
import 'package:replica/playback/playback_persistence.dart';
import 'package:replica/playback/replica_audio_handler.dart';

import 'support/test_backend.dart';

class _CompletingEngine extends NoopAudioEngineBackend {
  final completions = StreamController<void>.broadcast();
  final errors = StreamController<Object>.broadcast();
  final loadPositions = <Duration?>[];

  @override
  Stream<Object> get errorStream => errors.stream;

  @override
  Future<Duration?> loadFile(String path, {Duration? initialPosition}) {
    loadPositions.add(initialPosition);
    return super.loadFile(path, initialPosition: initialPosition);
  }

  @override
  Stream<void> get completedStream => completions.stream;

  Future<void> finishTrack() async {
    completions.add(null);
    await Future<void>.delayed(Duration.zero);
  }

  @override
  Future<void> dispose() async {
    await completions.close();
    await errors.close();
    await super.dispose();
  }
}

class _Downloads extends DownloadManager {
  _Downloads()
    : super(
        core: TestBackend((_) async => const {}),
        getStorageDir: () => '',
        ensureStoragePermission: () async => true,
      );

  final prefetched = <String>[];

  @override
  void prefetchTrack(TrackItem track) => prefetched.add(track.id);
}

TrackItem _track(String id, {bool local = true}) => TrackItem(
  id: id,
  title: id,
  artist: '',
  duration: '1:00',
  thumbnail: '',
  coverColor: Colors.black,
  filePath: local ? '$id.m4a' : null,
  isDownloaded: local,
);

void main() {
  late ReplicaPlaybackController controller;
  late _CompletingEngine engine;
  late List<String> played;
  late _Downloads downloads;
  setUp(() async {
    engine = _CompletingEngine();
    played = [];
    downloads = _Downloads();
    controller = ReplicaPlaybackController(
      downloadManager: downloads,
      persistence: PlaybackPersistence(getDataDir: () => ''),
      engine: engine,
      onTrackPlayed: (track) => played.add(track.id),
    );
    await controller.initialize();
    addTearDown(() async {
      await controller.dispose();
      downloads.dispose();
    });
  });

  testWidgets('Prefetch wraps the queue only for repeat all', (tester) async {
    final last = _track('last');
    await controller.playTrack(
      last,
      queue: [_track('first', local: false), last],
    );
    controller.cycleRepeatMode();
    await tester.pump(const Duration(seconds: 2));
    controller.cycleRepeatMode();
    await tester.pump(const Duration(seconds: 2));
    expect(downloads.prefetched, isEmpty);
    controller.cycleRepeatMode();
    await tester.pump(const Duration(seconds: 2));
    expect(downloads.prefetched, ['first']);
  });

  testWidgets('Shuffle prefetch follows explicit play-next edits', (
    tester,
  ) async {
    final current = _track('a');
    await controller.playTrack(
      current,
      queue: [current, _track('b', local: false)],
    );
    controller.toggleShuffle();
    await tester.pump(const Duration(seconds: 2));
    expect(downloads.prefetched, isEmpty);
    await controller.playNextInQueue(_track('c', local: false));
    await controller.playNextInQueue(_track('d', local: false));
    await controller.removeTrackFromQueueAndAdvance('d');
    await tester.pump(const Duration(seconds: 2));
    expect(downloads.prefetched, ['c']);
    await controller.playNextInQueue(_track('local'));
    await tester.pump(const Duration(seconds: 2));
    expect(downloads.prefetched, ['c']);
  });

  test('Resume prepares the file again after a runtime player error', () async {
    await controller.playTrack(_track('a'));
    await controller.seek(12000);
    engine.errors.add(StateError('Playback failed'));
    await Future<void>.delayed(Duration.zero);
    expect(controller.isPlaying, isFalse);
    await controller.resume();
    expect(engine.loadPositions, [null, const Duration(seconds: 12)]);
    expect(controller.isPlaying, isTrue);
  });

  test('Repeat all wraps a one-track queue and repeat off stops', () async {
    await controller.playTrack(_track('a'));
    await engine.finishTrack();
    expect(played, ['a', 'a']);
    expect(controller.isPlaying, isTrue);
    controller.cycleRepeatMode();
    await engine.finishTrack();
    expect(played, ['a', 'a']);
    expect(controller.isPlaying, isFalse);
  });

  test('Shuffle plays appended pages once before the queue ends', () async {
    await controller.playQueueShuffled([_track('a')]);
    controller.cycleRepeatMode();
    controller.appendTracksToQueue([
      _track('a'),
      _track('b'),
      _track('c'),
    ], expectedQueueGeneration: controller.queueGeneration);
    await engine.finishTrack();
    await engine.finishTrack();
    expect(played, unorderedEquals(['a', 'b', 'c']));
    await engine.finishTrack();
    expect(played, hasLength(3));
    expect(controller.isPlaying, isFalse);
  });
}

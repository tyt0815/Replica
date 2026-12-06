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

TrackItem _track(String id) => TrackItem(
  id: id,
  title: id,
  artist: '',
  duration: '1:00',
  thumbnail: '',
  coverColor: Colors.black,
  filePath: '$id.m4a',
  isDownloaded: true,
);

void main() {
  late ReplicaPlaybackController controller;
  late _CompletingEngine engine;
  late List<String> played;
  setUp(() async {
    engine = _CompletingEngine();
    played = [];
    final downloads = DownloadManager(
      core: TestBackend((_) async => const {}),
      getStorageDir: () => '',
      ensureStoragePermission: () async => true,
    );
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

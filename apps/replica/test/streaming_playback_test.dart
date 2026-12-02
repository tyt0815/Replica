import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/json_storage.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/playback/download_manager.dart';
import 'package:replica/playback/playback_persistence.dart';
import 'package:replica/playback/replica_audio_handler.dart';

import 'support/test_backend.dart';

class _StreamingTestEngine implements AudioEngineBackend {
  final _playing = StreamController<bool>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration?>.broadcast();
  final _completed = StreamController<void>.broadcast();
  final _error = StreamController<Object>.broadcast();

  final List<String> loadedStreams = [];
  final List<String> loadedFiles = [];
  bool failStream = false;
  bool playing = false;

  @override
  bool get supportsStreaming => true;

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  Stream<Duration> get positionStream => _position.stream;

  @override
  Stream<Duration?> get durationStream => _duration.stream;

  @override
  Stream<void> get completedStream => _completed.stream;

  @override
  Stream<Object> get errorStream => _error.stream;

  @override
  Future<void> initialize() async {}

  @override
  Future<Duration?> loadFile(String path, {Duration? initialPosition}) async {
    loadedFiles.add(path);
    return const Duration(seconds: 180);
  }

  @override
  Future<Duration?> loadStream(
    String videoId, {
    Duration? initialPosition,
  }) async {
    if (failStream) {
      throw Exception('stream failed');
    }
    loadedStreams.add(videoId);
    return const Duration(seconds: 180);
  }

  @override
  Future<void> play() async {
    playing = true;
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    playing = false;
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> stop() async {
    playing = false;
    _playing.add(false);
  }

  @override
  Future<void> dispose() async {
    await _playing.close();
    await _position.close();
    await _duration.close();
    await _completed.close();
    await _error.close();
  }
}

class _MemoryJsonStore extends JsonFileStore {
  @override
  Future<Object?> read(File file) async => throw const FileSystemException();

  @override
  Future<void> write(File file, Object data) async {}
}

void main() {
  test(
    'streams undownloaded track immediately while downloading in background',
    () async {
      final downloadStarted = Completer<void>();
      final downloadFinish = Completer<String>();
      final backend = TestBackend((request) async {
        if (request['op'] == 'download_track') {
          if (!downloadStarted.isCompleted) downloadStarted.complete();
          final path = await downloadFinish.future;
          return {
            'downloaded': {
              'video_id': request['video_id'],
              'title': request['title'],
              'artist': request['artist'],
              'duration': request['duration'],
              'file_path': path,
              'bytes': 123456,
            },
          };
        }
        return const {};
      });
      final engine = _StreamingTestEngine();
      final manager = DownloadManager(
        core: backend,
        getStorageDir: () => '/tmp/music',
        ensureStoragePermission: () async => true,
        fileExistsOverride: (_) => true,
      );
      final persistence = PlaybackPersistence(
        store: _MemoryJsonStore(),
        getDataDir: () => 'stream-test',
      );
      final controller = ReplicaPlaybackController(
        downloadManager: manager,
        persistence: persistence,
        engine: engine,
      );
      addTearDown(controller.dispose);
      addTearDown(persistence.dispose);
      addTearDown(manager.dispose);

      const track = TrackItem(
        id: 'dQw4w9WgXcQ',
        title: 'Stream Track',
        artist: 'Artist',
        duration: '3:00',
        coverColor: Colors.red,
      );

      await controller.playTrack(track, queue: const [track]);

      expect(engine.loadedStreams, ['dQw4w9WgXcQ']);
      expect(engine.loadedFiles, isEmpty);
      expect(engine.playing, isTrue);
      expect(controller.snapshot.value?.isPlaying, isTrue);
      expect(controller.snapshot.value?.track.isDownloaded, isFalse);

      await downloadStarted.future.timeout(const Duration(seconds: 3));
      downloadFinish.complete('/tmp/music/dQw4w9WgXcQ.opus');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(controller.snapshot.value?.track.isDownloaded, isTrue);
      expect(
        controller.snapshot.value?.track.filePath,
        '/tmp/music/dQw4w9WgXcQ.opus',
      );
    },
  );

  test('falls back to download-then-play when streaming load fails', () async {
    final backend = TestBackend((request) async {
      if (request['op'] == 'download_track') {
        return {
          'downloaded': {
            'video_id': request['video_id'],
            'title': request['title'],
            'artist': request['artist'],
            'duration': request['duration'],
            'file_path': '/tmp/music/dQw4w9WgXcQ.opus',
            'bytes': 123456,
          },
        };
      }
      return const {};
    });
    final engine = _StreamingTestEngine()..failStream = true;
    final manager = DownloadManager(
      core: backend,
      getStorageDir: () => '/tmp/music',
      ensureStoragePermission: () async => true,
      fileExistsOverride: (_) => true,
    );
    final persistence = PlaybackPersistence(
      store: _MemoryJsonStore(),
      getDataDir: () => 'stream-fallback-test',
    );
    final controller = ReplicaPlaybackController(
      downloadManager: manager,
      persistence: persistence,
      engine: engine,
    );
    addTearDown(controller.dispose);
    addTearDown(persistence.dispose);
    addTearDown(manager.dispose);

    const track = TrackItem(
      id: 'dQw4w9WgXcQ',
      title: 'Fallback Track',
      artist: 'Artist',
      duration: '3:00',
      coverColor: Colors.blue,
    );

    await controller.playTrack(track, queue: const [track]);

    expect(engine.loadedStreams, isEmpty);
    expect(engine.loadedFiles, ['/tmp/music/dQw4w9WgXcQ.opus']);
    expect(engine.playing, isTrue);
  });
}

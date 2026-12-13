import 'support/test_json_store.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/platform_adapters.dart';
import 'package:replica/core/replica_music_core.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/models/video_metadata.dart';
import 'package:replica/playback/replica_audio_handler.dart';
import 'package:replica/theme/replica_theme.dart';
import 'package:replica/ui/replica_button_surface.dart';
import 'package:replica/ui/replica_music_app.dart';
import 'package:replica/ui/player_circle_button.dart';
import 'package:replica/ui/video_watch_pane.dart';

class _DelayedStartupAdapters extends _FakeMediaAdapters {
  _DelayedStartupAdapters({super.dataDir});

  final environmentReady = Completer<void>();
  final sessionReady = Completer<Map<String, dynamic>?>();

  @override
  Future<AppEnvironmentInfo> loadEnvironment({
    String fallbackVersion = '0.1.0',
  }) async {
    await environmentReady.future;
    return super.loadEnvironment(fallbackVersion: fallbackVersion);
  }

  @override
  Future<Map<String, dynamic>?> readWebSession() => sessionReady.future;
}

class _FakeMediaAdapters extends PlatformAdapters {
  _FakeMediaAdapters({this.dataDir = '', this.isFoldable = false});

  final String dataDir;
  final bool isFoldable;
  final List<String> sharedSubjects = [];
  final List<String> sharedPaths = [];
  @override
  bool get supportsInlineVideo => true;

  @override
  Future<AppEnvironmentInfo> loadEnvironment({
    String fallbackVersion = '0.1.0',
  }) async {
    return AppEnvironmentInfo(
      version: fallbackVersion,
      cacheDir: Directory.systemTemp.path,
      storageDir: 'C:\\temp\\storage',
      dataDir: dataDir,
      isFoldable: isFoldable,
    );
  }

  @override
  Future<Map<String, dynamic>?> readWebSession() async => null;

  @override
  Future<bool> shareTextFile({
    required String path,
    String? subject,
    String? text,
  }) async {
    sharedPaths.add(path);
    if (subject != null) {
      sharedSubjects.add(subject);
    }
    return true;
  }
}

class _FakeAudioEngine implements AudioEngineBackend {
  final List<String> loadedPaths = [];
  final List<Duration> seekCalls = [];
  final StreamController<bool> _playing = StreamController<bool>.broadcast();
  final StreamController<Duration> _position =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _duration =
      StreamController<Duration?>.broadcast();
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _error = StreamController<Object>.broadcast();

  void emitPlaying(bool value) => _playing.add(value);
  void emitPosition(Duration value) => _position.add(value);
  void emitCompleted() => _completed.add(null);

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
    loadedPaths.add(path);
    _duration.add(const Duration(seconds: 200));
    _position.add(initialPosition ?? Duration.zero);
    return const Duration(seconds: 200);
  }

  @override
  Future<void> play() async => _playing.add(true);

  @override
  Future<void> pause() async => _playing.add(false);

  @override
  Future<void> seek(Duration position) async {
    seekCalls.add(position);
    _position.add(position);
  }

  @override
  Future<void> stop() async => _playing.add(false);

  @override
  Future<void> dispose() async {
    await _playing.close();
    await _position.close();
    await _duration.close();
    await _completed.close();
    await _error.close();
  }
}

class _FakeMediaCore extends _FakeUpdateCore {
  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    if (request['op'] == 'list_downloaded') {
      return {
        'tracks': [
          {
            'video_id': 'track-1',
            'title': 'First Track',
            'artist': 'Artist One',
            'duration': '3:20',
            'thumbnail': '',
            'file_path': 'C:\\temp\\storage\\track-1.m4a',
          },
          {
            'video_id': 'track-2',
            'title': 'Second Track',
            'artist': 'Artist Two',
            'duration': '4:10',
            'thumbnail': '',
            'file_path': 'C:\\temp\\storage\\track-2.m4a',
          },
        ],
      };
    }
    return super.invoke(request);
  }
}

class _CountingPlaylistCore extends _FakeMediaCore {
  int playlistChecks = 0;

  @override
  bool isReplicaPlaylist(String rawTitle) {
    playlistChecks++;
    return super.isReplicaPlaylist(rawTitle);
  }
}

class _FakeUpdateCore extends ReplicaMusicCoreBridge {
  UpdateDownloadProgress mockProgress = const UpdateDownloadProgress(
    downloadedBytes: 0,
    totalBytes: 0,
  );
  Map<String, UpdateDownloadProgress> mockTrackProgress = const {};
  Completer<Map<String, dynamic>>? downloadCompleter;
  bool cancelCalled = false;

  @override
  String get coreVersion => '0.16.1';

  @override
  bool get isNativeLoaded => true;

  @override
  UpdateDownloadProgress readUpdateDownloadProgress() => mockProgress;

  @override
  Map<String, UpdateDownloadProgress> readTrackDownloadProgress() =>
      mockTrackProgress;

  @override
  void cancelUpdateDownload() {
    cancelCalled = true;
    if (downloadCompleter != null && !downloadCompleter!.isCompleted) {
      downloadCompleter!.completeError(Exception('cancelled'));
    }
  }

  @override
  bool isReplicaPlaylist(String rawTitle) =>
      rawTitle.trim().endsWith('.rm') && rawTitle.trim().length > 3;

  @override
  String toDisplayPlaylistTitle(String rawTitle) =>
      stripPlaylistTimestampAndSuffix(rawTitle);

  @override
  String? toRemotePlaylistTitle(String displayTitle) =>
      displayTitle.trim().isEmpty ? null : '${displayTitle.trim()}.rm';

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    switch (request['op']) {
      case 'check_update':
        return {
          'update': {
            'update_available': true,
            'current_version': '0.16.1',
            'latest_version': '0.16.2',
            'tag_name': 'v0.16.2',
            'release_notes': '테스트용 신규 릴리스',
            'asset_name': 'ReplicaMusic-0.16.2.apk',
            'asset_size': 40 * 1024 * 1024,
            'asset_url': 'https://github.com/tyt0815/ReplicaMusic/releases/download/v0.16.2/ReplicaMusic-0.16.2.apk',
          },
        };
      case 'download_update':
        return downloadCompleter?.future ??
            Future.value({
              'downloaded': {
                'path': 'C:\\temp\\cache\\update\\ReplicaMusic-0.16.2.apk',
              },
            });
      case 'list_error_reports':
        return {
          'reports': [
            {
              'id': 'err-1',
              'fingerprint': 'fp-old',
              'title': 'Older Error',
              'body': 'older details',
              'created_at_ms': 1700000000000,
            },
            {
              'id': 'err-2',
              'fingerprint': 'fp-new',
              'title': 'Newest Error',
              'body': 'newest details',
              'created_at_ms': 1800000000000,
            },
          ],
        };
      case 'list_downloaded':
        return {'tracks': <dynamic>[]};
      default:
        return <String, dynamic>{};
    }
  }
}

class _FakeShortsCore extends _FakeSearchVideoCore {
  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    if (request['op'] == 'home_feed') {
      return {
        'tracks': [
          {'video_id': 'video123456', 'title': 'Regular fixture'},
        ],
        'shorts_shelves': [
          {
            'insert_index': 0,
            'title': 'Shorts',
            'items': [
              {'video_id': 'short123456', 'title': 'Short fixture'},
            ],
          },
        ],
      };
    }
    return super.invoke(request);
  }
}

void main() {
  testWidgets('Shorts and regular videos use one player in every layout', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 840);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ReplicaMusicApp(
        core: _FakeShortsCore(),
        adapters: _FakeMediaAdapters(),
        audioEngine: _FakeAudioEngine(),
        jsonStore: TestJsonStore(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-short-card-short123456')));
    await tester.pumpAndSettle();
    final surface = tester.element(find.byType(InlineVideoSurface));
    for (final size in [
      const Size(360, 840),
      const Size(840, 710),
      const Size(710, 840),
      const Size(840, 360),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final pane = tester.widget<VideoWatchPane>(find.byType(VideoWatchPane));
      expect(pane.session.track.id, 'short123456');
      expect(find.byType(VideoPlayerViewport), findsOneWidget);
      expect(tester.element(find.byType(InlineVideoSurface)), same(surface));
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byTooltip('전체화면'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fullscreen-video')), findsOneWidget);
    expect(find.byKey(const Key('video-seek-slider')), findsOneWidget);
    expect(tester.element(find.byType(InlineVideoSurface)), same(surface));
    await tester.tap(find.byTooltip('전체화면 닫기'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(360, 840);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('video-card-video123456')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<VideoWatchPane>(find.byType(VideoWatchPane))
          .session
          .track
          .id,
      'video123456',
    );
    expect(find.byType(VideoPlayerViewport), findsOneWidget);
    expect(find.byType(InlineVideoSurface), findsOneWidget);
  });

  testWidgets(
    'Home pull-to-refresh keeps the feed and uses one loading indicator',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final core = _FakeVideoFeedCore();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeMediaAdapters(),
          audioEngine: _FakeAudioEngine(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.home_outlined));
      await tester.pumpAndSettle();
      final list = find.byKey(const Key('home-video-feed'));
      core.pendingHomeRefresh = Completer<Map<String, dynamic>>();
      final refresh = tester
          .state<RefreshIndicatorState>(
            find.ancestor(of: list, matching: find.byType(RefreshIndicator)),
          )
          .show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      expect(
        find.descendant(
          of: list,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('video-card-home0000001')),
        findsOneWidget,
      );
      core.pendingHomeRefresh!.complete({
        'tracks': [
          {'video_id': 'home0000099', 'title': '새 홈 영상', 'artist': '채널'},
        ],
      });
      await tester.pumpAndSettle();
      await refresh;
      expect(
        find.byKey(const ValueKey('video-card-home0000001')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('video-card-home0000099')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'My page, subscriptions and library pull-to-refresh use one loading indicator',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final core = _FakeWatchableMusicCore();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeLoggedInAdapters(),
          audioEngine: _FakeAudioEngine(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      final selectedMyPageSurface = tester.widget<ReplicaButtonSurface>(
        find.ancestor(
          of: find.byKey(const Key('dock-my-page-button')),
          matching: find.byType(ReplicaButtonSurface),
        ),
      );
      expect(selectedMyPageSurface.color, replicaAccentColor);
      expect(
        (selectedMyPageSurface.shape as CircleBorder).side,
        BorderSide.none,
      );
      final myPage = find.byKey(const Key('my-page'));
      expect(find.text('Account watched video'), findsOneWidget);
      expect(find.text('Ordinary YouTube playlist'), findsOneWidget);
      core.pendingHistory = Completer<Map<String, dynamic>>();
      core.pendingPlaylists = Completer<Map<String, dynamic>>();
      final myPageRefresh = tester
          .state<RefreshIndicatorState>(
            find.ancestor(of: myPage, matching: find.byType(RefreshIndicator)),
          )
          .show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      expect(
        find.descendant(
          of: myPage,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      expect(find.text('Account watched video'), findsOneWidget);
      expect(find.text('Ordinary YouTube playlist'), findsOneWidget);
      core.pendingHistory!.complete({
        'tracks': [
          {
            'video_id': 'watch999999',
            'title': '새 시청 기록',
            'artist': 'YouTube channel',
            'duration': '2:00',
          },
        ],
      });
      core.pendingPlaylists!.complete({
        'playlists': [
          {'id': 'PLfresh', 'title': '새 재생목록', 'url': '/playlist?list=PLfresh'},
        ],
      });
      await tester.pumpAndSettle();
      await myPageRefresh;
      expect(find.text('새 시청 기록'), findsOneWidget);
      expect(find.text('새 재생목록'), findsOneWidget);
      core.pendingHistory = null;
      core.pendingPlaylists = null;

      await tester.tap(find.byIcon(Icons.subscriptions_outlined));
      await tester.pumpAndSettle();
      final unselectedMyPageSurface = tester.widget<ReplicaButtonSurface>(
        find.ancestor(
          of: find.byKey(const Key('dock-my-page-button')),
          matching: find.byType(ReplicaButtonSurface),
        ),
      );
      expect(unselectedMyPageSurface.color, Colors.white);
      final subFeed = find.byKey(const Key('subscriptions-video-feed'));
      expect(
        find.byKey(const ValueKey('video-card-sub0000001')),
        findsOneWidget,
      );
      core.pendingSubscriptions = Completer<Map<String, dynamic>>();
      final subRefresh = tester
          .state<RefreshIndicatorState>(
            find.ancestor(of: subFeed, matching: find.byType(RefreshIndicator)),
          )
          .show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      expect(
        find.descendant(
          of: subFeed,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('video-card-sub0000001')),
        findsOneWidget,
      );
      core.pendingSubscriptions!.complete({
        'tracks': [
          {
            'video_id': 'sub0000099',
            'title': '새 구독 영상',
            'artist': '구독 채널',
            'duration': '4:00',
          },
        ],
      });
      await tester.pumpAndSettle();
      await subRefresh;
      expect(
        find.byKey(const ValueKey('video-card-sub0000099')),
        findsOneWidget,
      );
      core.pendingSubscriptions = null;

      await tester.tap(find.byIcon(Icons.music_note_outlined));
      await tester.pumpAndSettle();
      final libRefreshFinder = find.byKey(
        const Key('library-refresh-indicator'),
      );
      core.pendingPopularMusic = Completer<Map<String, dynamic>>();
      final libRefresh = tester
          .state<RefreshIndicatorState>(libRefreshFinder)
          .show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      expect(
        find.descendant(
          of: find.descendant(
            of: libRefreshFinder,
            matching: find.byType(ListView),
          ),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      core.pendingPopularMusic!.complete({'sections': const []});
      await tester.pumpAndSettle();
      await libRefresh;
      core.pendingPopularMusic = null;
    },
  );

  testWidgets('Repeated search keeps visible results and shares the request', (
    tester,
  ) async {
    final core = _FakeWatchableMusicCore();
    await tester.pumpWidget(
      ReplicaMusicApp(
        jsonStore: TestJsonStore(),
        core: core,
        adapters: _FakeLoggedInAdapters(),
        audioEngine: _FakeAudioEngine(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.search_outlined));
    await tester.pumpAndSettle();
    final input = find.byKey(const Key('search-input'));
    await tester.enterText(input, 'query');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Search Video'), findsOneWidget);
    core.pendingSearch = Completer<Map<String, dynamic>>();
    for (var i = 0; i < 2; i++) {
      await tester.showKeyboard(input);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(find.text('Search Video'), findsOneWidget);
    }
    expect(core.searchRequests, 2);
    core.pendingSearch!.complete({
      'tracks': [
        {'video_id': 'updated', 'title': 'Updated search video'},
      ],
    });
    await tester.pumpAndSettle();
    expect(find.text('Updated search video'), findsOneWidget);
  });

  testWidgets(
    'Subscription channel revisits reuse results and all channels remain reachable',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final core = _FakeWatchableMusicCore();
      core.pendingSubscriptions = Completer<Map<String, dynamic>>()
        ..complete({
          'channels': [
            for (var i = 1; i <= 24; i++)
              {'id': 'UC$i', 'title': '채널 $i', 'url': '/channel/UC$i'},
          ],
          'tracks': [],
        });
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeLoggedInAdapters(),
          audioEngine: _FakeAudioEngine(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.subscriptions_outlined));
      await tester.pumpAndSettle();
      for (final id in ['UC1', 'UC2', 'UC1']) {
        await tester.tap(find.byKey(Key('subscribed-channel-$id')));
        await tester.pumpAndSettle();
        expect(find.text('영상 /channel/$id'), findsOneWidget);
      }
      expect(core.channelFeedRequests, ['/channel/UC1', '/channel/UC2']);
      await tester.tap(find.byKey(const Key('subscriptions-channel-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('subscriptions-all-button')));
      await tester.pumpAndSettle();
      expect(find.text('모든 구독 채널'), findsOneWidget);
      final list = find.byKey(const Key('all-subscriptions-page'));
      final last = find.byKey(const Key('all-subscribed-channel-UC24'));
      expect(last, findsNothing);
      await tester.scrollUntilVisible(
        last,
        350,
        scrollable: find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        ),
      );
      expect(last, findsOneWidget);
      expect(
        find.byKey(const Key('all-subscribed-toggle-UC24')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Playlist selection reuses the filter and scrolls to later destinations',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('replica-playlist-edit-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = TestJsonStore();
      final cache = File(
        '${dir.path}${Platform.pathSeparator}playlists_cache.json',
      );
      await store.write(cache, [
        for (var i = 0; i < 32; i++)
          {'id': 'local-$i', 'remote_title': '목록 $i.rm', 'is_remote': false},
      ]);
      final core = _CountingPlaylistCore();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: store,
          core: core,
          adapters: _FakeMediaAdapters(dataDir: dir.path),
          audioEngine: _FakeAudioEngine(),
        ),
      );
      await tester.pumpAndSettle();
      final checks = core.playlistChecks;
      expect(checks, greaterThanOrEqualTo(32));
      await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('First Track'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('playlist-edit-add-to-playlist')));
      await tester.pumpAndSettle();
      final destination = find.byKey(const Key('playlist-check-row-local-31'));
      expect(destination, findsNothing);
      final dialog = find.byKey(const Key('add-tracks-to-playlist-dialog'));
      await tester.scrollUntilVisible(
        destination,
        180,
        scrollable: find.descendant(
          of: dialog,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(destination);
      await tester.pumpAndSettle();
      expect(core.playlistChecks, checks);
      await tester.tap(find.byKey(const Key('save-dialog-confirm')));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(core.playlistChecks, greaterThan(checks));
      final saved = (await store.read(cache)) as List<dynamic>;
      final target = saved.singleWhere((item) => item['id'] == 'local-31');
      expect(target['tracks'].single['video_id'], 'track-1');
    },
  );

  testWidgets('Main tabs display pull-to-refresh below their headers', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 840);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ReplicaMusicApp(
        jsonStore: TestJsonStore(),
        core: _FakeWatchableMusicCore(),
        adapters: _FakeLoggedInAdapters(),
        audioEngine: _FakeAudioEngine(),
      ),
    );
    await tester.pumpAndSettle();
    for (final (title, navigation) in [
      ('홈', find.byIcon(Icons.home_outlined)),
      ('음악', find.byIcon(Icons.music_note_outlined)),
      ('내 페이지', find.byKey(const Key('dock-my-page-button'))),
      ('구독', find.byIcon(Icons.subscriptions_outlined)),
    ]) {
      await tester.tap(navigation);
      await tester.pumpAndSettle();
      final header = find.byKey(ValueKey('tab-header-$title')).hitTestable();
      final headerBottom = tester.getBottomLeft(header).dy;
      final gesture = await tester.startGesture(Offset(180, headerBottom + 80));
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 280));
      await tester.pump(const Duration(milliseconds: 200));
      final progress = find.byType(RefreshProgressIndicator).hitTestable();
      expect(progress, findsOneWidget, reason: title);
      expect(
        tester.getTopLeft(progress).dy,
        greaterThanOrEqualTo(headerBottom),
        reason: title,
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Account history streams videos and never uses music history when signed out or failed',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final core = _FakeWatchableMusicCore();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeMediaAdapters(),
          audioEngine: _FakeAudioEngine(),
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      expect(core.watchHistoryRequests, isEmpty);
      expect(find.text('YouTube에 로그인하면 시청 기록을 볼 수 있습니다.'), findsOneWidget);
      expect(find.text('Music Clip'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      core.failHistory = true;
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeLoggedInAdapters(),
          audioEngine: _FakeAudioEngine(),
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      expect(find.text('시청 기록을 불러오지 못했습니다. 다시 시도'), findsOneWidget);
      expect(find.text('Music Clip'), findsNothing);
      core.failHistory = false;
      await tester.tap(find.text('시청 기록을 불러오지 못했습니다. 다시 시도'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Account watched video'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<VideoWatchPane>(find.byType(VideoWatchPane))
            .session
            .track
            .id,
        'watch123456',
      );
      expect(core.downloadRequests, isEmpty);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      final requestsBeforeRefresh = core.watchHistoryRequests.length;
      core.pendingHistory = Completer<Map<String, dynamic>>();
      core.pendingPlaylists = Completer<Map<String, dynamic>>();
      final refresh = tester.state<RefreshIndicatorState>(
        find
            .ancestor(
              of: find.byKey(const Key('my-page')),
              matching: find.byType(RefreshIndicator),
            )
            .first,
      );
      unawaited(refresh.show());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        core.watchHistoryRequests.length,
        greaterThan(requestsBeforeRefresh),
      );
      await tester.tap(find.byKey(const Key('my-page-logout')));
      await tester.pump();
      core.pendingHistory!.complete({
        'tracks': [
          {
            'video_id': 'private1234',
            'title': 'Private previous account video',
          },
        ],
      });
      core.pendingPlaylists!.complete({
        'playlists': [
          {
            'id': 'PLprivate',
            'title': 'Private previous account playlist',
            'url': '/playlist?list=PLprivate',
          },
        ],
      });
      await tester.pumpAndSettle();
      expect(find.text('Private previous account video'), findsNothing);
      expect(find.text('Private previous account playlist'), findsNothing);
      expect(find.text('Account watched video'), findsNothing);
      expect(find.text('YouTube에 로그인하면 시청 기록을 볼 수 있습니다.'), findsOneWidget);
    },
  );

  testWidgets(
    'Popular music retries, supports favorite countries, opens video playlists and plays videos',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final core = _FakePopularMusicCore()..failPopular = true;
      final engine = _FakeAudioEngine();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeMediaAdapters(),
          audioEngine: engine,
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('playlist-tile-all-songs')), findsOneWidget);
      await tester.tap(find.byKey(const Key('playlist-more-all-songs')));
      await tester.pumpAndSettle();
      expect(find.text('영상으로 재생'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('popular-music-retry')), findsOneWidget);
      core.failPopular = false;
      await tester.tap(find.byKey(const Key('popular-music-retry')));
      await tester.pumpAndSettle();
      expect(core.popularRequests.last['refresh'], isTrue);
      expect(
        tester.getTopLeft(find.text('재생목록')).dy,
        lessThan(tester.getTopLeft(find.text('추천 음악')).dy),
      );
      expect(
        tester.getTopLeft(find.text('추천 음악')).dy,
        lessThan(
          tester
              .getTopLeft(find.byKey(const Key('music-region-chip-local')))
              .dy,
        ),
      );
      expect(find.text('현재 위치'), findsOneWidget);

      await tester.tap(find.byKey(const Key('music-region-favorites-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('music-region-opt-JP')));
      await tester.pumpAndSettle();
      expect(find.text('즐겨찾기한 국가'), findsOneWidget);
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('music-region-chip-JP')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('music-region-chip-JP')));
      await tester.pumpAndSettle();
      expect(core.popularRequests.last['country'], 'JP');

      expect(find.text('Top playlists'), findsOneWidget);
      final playlistMenu = find.byKey(
        const ValueKey('popular-music-playlist-menu-PLchart'),
      );
      await tester.ensureVisible(playlistMenu);
      await tester.tap(playlistMenu);
      await tester.pumpAndSettle();
      expect(find.text('재생'), findsOneWidget);
      expect(find.text('음악 재생'), findsOneWidget);
      expect(find.text('열기'), findsNothing);
      expect(find.text('YouTube에서 보기'), findsNothing);
      await tester.tap(find.text('음악 재생'));
      await tester.pumpAndSettle();
      expect(engine.loadedPaths, isNotEmpty);

      await tester.tap(playlistMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('재생'));
      await tester.pumpAndSettle();
      expect(find.byType(VideoWatchPane), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      final playlist = find.byKey(const Key('popular-music-playlist-PLchart'));
      await tester.ensureVisible(playlist);
      await tester.tap(playlist);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('account-playlist-videos')), findsOneWidget);
      expect(
        core.playlistRequests.first['url'],
        '/playlist?list=PLchart&start_radio=1',
      );
      expect(find.text('Chart cached song'), findsOneWidget);
      await tester.tap(find.text('Chart cached song'));
      await tester.pumpAndSettle();
      expect(find.byType(VideoWatchPane), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      final song = find.byKey(const Key('popular-music-song-new-track-1'));
      await tester.ensureVisible(song);
      await tester.tap(song);
      await tester.pumpAndSettle();
      expect(find.byType(VideoWatchPane), findsOneWidget);
      for (final size in [
        const Size(840, 360),
        const Size(710, 840),
        const Size(840, 710),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Account playlists include ordinary lists and stream their videos',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(416, 850);
      addTearDown(tester.view.reset);
      final core = _FakeWatchableMusicCore();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeLoggedInAdapters(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('my-page-logout')), findsOneWidget);
      final card = find.byKey(const Key('account-playlist-card-PLordinary'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      final thumbnail = find.byKey(
        const Key('account-playlist-thumbnail-PLordinary'),
      );
      final size = tester.getSize(thumbnail);
      expect(size.width / size.height, closeTo(16 / 9, 0.001));
      expect(size.width, closeTo(175.1, 2));
      expect(find.text('Account Music'), findsNothing);
      expect(find.text('Account Music.rm'), findsOneWidget);
      await tester.drag(
        find.byKey(const Key('my-page')),
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();
      expect(
        core.accountPlaylistRequests.any(
          (request) => request['continuation'] == 'playlists-next',
        ),
        isTrue,
      );
      expect(
        find.byKey(const Key('account-playlist-card-PLmusic')),
        findsOneWidget,
      );
      expect(find.text('좋아요 표시한 동영상'), findsOneWidget);
      await tester.ensureVisible(card);
      await tester.tap(find.text('Ordinary YouTube playlist'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('account-playlist-videos')), findsOneWidget);
      expect(
        core.accountPlaylistVideoRequests.single['url'],
        '/playlist?list=PLordinary',
      );
      await tester.tap(find.text('Account playlist video'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<VideoWatchPane>(find.byType(VideoWatchPane))
            .session
            .track
            .id,
        'playlist123',
      );
      expect(core.downloadRequests, isEmpty);
    },
  );

  testWidgets(
    'My page shows profile and history, stacks settings and applies thumbnail radius',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final core = _FakeWatchableMusicCore();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeLoggedInAdapters(),
          audioEngine: _FakeAudioEngine(),
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Music Clip'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('my-page')), findsOneWidget);
      expect(find.text('geun'), findsOneWidget);
      expect(find.text('@sample-user'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('my-page-avatar'))),
        const Size.square(64),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('my-page')),
          matching: find.text('Account watched video'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('my-page')),
          matching: find.text('Music Clip'),
        ),
        findsNothing,
      );
      tester.view.physicalSize = const Size(360, 360);
      await tester.pumpAndSettle();
      final settingsButton = find.byKey(const Key('my-page-settings-button'));
      final pinnedPosition = tester.getTopLeft(settingsButton);
      await tester.drag(
        find.byKey(const Key('my-page')),
        const Offset(0, -240),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('tab-header-내 페이지')).hitTestable(),
        findsNothing,
      );
      expect(tester.getTopLeft(settingsButton), pinnedPosition);
      expect(settingsButton.hitTestable(), findsOneWidget);
      await tester.tap(find.byKey(const Key('my-page-settings-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-pane')), findsOneWidget);
      tester.view.physicalSize = const Size(360, 840);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-advanced-row')), findsNothing);
      expect(
        tester.widget<VideoAppearance>(find.byType(VideoAppearance)).radius,
        5,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('my-page-settings-button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('my-history-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('watch-history-feed')), findsOneWidget);
      expect(
        core.watchHistoryRequests.any(
          (request) => request['continuation'] == 'history-next',
        ),
        isTrue,
      );
      expect(
        core.watchHistoryRequests.every(
          (request) => request['session'] != null,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'Music player uses a bare vertical menu and opens the matching stream',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: _FakeWatchableMusicCore(),
          adapters: _FakeMediaAdapters(),
          audioEngine: _FakeAudioEngine(),
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Music Clip'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mini-player-open-sheet')));
      await tester.pumpAndSettle();
      final menu = find.byKey(const Key('now-playing-more-button'));
      expect(tester.widget<IconButton>(menu).icon, isA<Icon>());
      expect(
        (tester.widget<IconButton>(menu).icon as Icon).icon,
        Icons.more_vert_rounded,
      );
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('영상으로 보기'));
      await tester.pumpAndSettle();
      final pane = tester.widget<VideoWatchPane>(find.byType(VideoWatchPane));
      expect(pane.session.track.id, 'video123456');
      expect(find.byType(InlineVideoSurface), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final validSettings in [true, false]) {
    testWidgets(
      'Initial UI applies local settings before showing without waiting for session ($validSettings)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(840, 710);
        addTearDown(tester.view.reset);
        final dir = await tester.runAsync(() async {
          final dir = await Directory.systemTemp.createTemp('replica-startup-');
          await File('${dir.path}/app_settings.json').writeAsString(
            validSettings
                ? jsonEncode({
                    'theme_mode': 'dark',
                    'now_playing_on_right': true,
                    'split_workspace_width': 410,
                  })
                : '{broken',
          );
          return dir;
        });
        addTearDown(() => dir!.delete(recursive: true));
        final adapters = _DelayedStartupAdapters(dataDir: dir!.path);
        await tester.pumpWidget(
          ReplicaMusicApp(
            jsonStore: TestJsonStore(),
            core: _FakeMediaCore(),
            adapters: adapters,
            audioEngine: _FakeAudioEngine(),
          ),
        );
        expect(find.byType(MaterialApp), findsNothing);
        adapters.environmentReady.complete();
        await tester.pump();
        await tester.pump();
        expect(find.byType(MaterialApp), findsOneWidget);
        expect(adapters.sessionReady.isCompleted, isFalse);
        expect(
          tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
          validSettings ? ThemeMode.dark : ThemeMode.system,
        );
        final media = tester.getRect(
          find.byKey(const Key('unfolded-now-playing-pane')),
        );
        final navigation = tester.getRect(
          find.byKey(const Key('bottom-nav-bar')),
        );
        expect(media.left > navigation.left, validSettings);
        if (validSettings) {
          expect(media.left, closeTo(418, 1));
        }
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.getRect(find.byKey(const Key('unfolded-now-playing-pane'))),
          media,
        );
        adapters.sessionReady.complete(null);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Video autoplay setting survives a full app restart', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 840);
    addTearDown(tester.view.reset);
    final directory = Directory.systemTemp.createTempSync('replica-autoplay-');
    addTearDown(() => directory.deleteSync(recursive: true));
    Future<void> openVideo() async {
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(persistWrites: true),
          core: _FakeSearchVideoCore(),
          adapters: _FakeLoggedInAdapters(dataDir: directory.path),
          audioEngine: _FakeAudioEngine(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('search-input')), 'demo');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search Video'));
      await tester.pumpAndSettle();
    }

    await openVideo();
    expect(find.byTooltip('자동재생 켜짐'), findsOneWidget);
    await tester.tap(find.byKey(const Key('video-autoplay-toggle')));
    await tester.pumpAndSettle();
    final settingsFile = File('${directory.path}/app_settings.json');
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (settingsFile.existsSync() &&
          jsonDecode(settingsFile.readAsStringSync())['video_autoplay'] ==
              false) {
        break;
      }
    }
    expect(
      jsonDecode(settingsFile.readAsStringSync())['video_autoplay'],
      false,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await openVideo();
    expect(find.byTooltip('자동재생 꺼짐'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    for (var attempt = 0; attempt < 10; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  });

  test(
    'formatTotalTracksDuration computes hh:mm:ss across m:ss and h:mm:ss',
    () {
      const sampleTracks = [
        TrackItem(
          id: 'a',
          title: 'A',
          artist: 'Artist',
          duration: '3:20',
          coverColor: Colors.red,
        ),
        TrackItem(
          id: 'b',
          title: 'B',
          artist: 'Artist',
          duration: '1:02:45',
          coverColor: Colors.blue,
        ),
        TrackItem(
          id: 'c',
          title: 'C',
          artist: 'Artist',
          duration: 'LIVE',
          coverColor: Colors.green,
        ),
      ];
      expect(formatTotalTracksDuration(const []), '00:00:00');
      expect(formatTotalTracksDuration(sampleTracks), '01:06:05');
    },
  );

  test('Versioned playlist timestamp and per-device history helpers parse titles accurately', () {
    expect(parsePlaylistTimestamp('Drive.1795747025.rm'), 1795747025);
    expect(parsePlaylistTimestamp('Drive.rm'), 0);
    expect(parsePlaylistTimestamp('Ver 2.0.1795747025.rm'), 1795747025);
    expect(parsePlaylistTimestamp('History.OO의 폴드8.rm'), 0);

    expect(stripPlaylistTimestampAndSuffix('Drive.1795747025.rm'), 'Drive');
    expect(stripPlaylistTimestampAndSuffix('Ver 2.0.1795747025.rm'), 'Ver 2.0');
    expect(stripPlaylistTimestampAndSuffix('History.OO의 폴드8.rm'), 'OO의 폴드8');

    expect(
      buildVersionedRemoteTitle('Drive.1700000000.rm', 1795747025),
      'Drive.1795747025.rm',
    );
    expect(sanitizeDeviceName('OO의.폴드8'), 'OO의 폴드8');
    expect(buildHistoryRemoteTitle('OO의 폴드8'), 'History.OO의 폴드8.rm');
    expect(isHistoryRemoteTitle('History.OO의 폴드8.rm'), isTrue);
    expect(isHistoryRemoteTitle('History.rm'), isTrue);
    expect(isHistoryRemoteTitle('Drive.1795747025.rm'), isFalse);
    expect(extractHistoryDeviceName('History.OO의 폴드8.rm'), 'OO의 폴드8');
    expect(extractHistoryDeviceName('History.rm'), isNull);
  });

  test('Video views and publication age use one compact unit', () {
    final now = DateTime.utc(2025, 2, 6, 12);
    expect(formatVideoMetadata('1,023 Views', now: now), '조회수 1023');
    expect(formatVideoMetadata('10K views', now: now), '조회수 1만');
    expect(formatVideoMetadata('조회수 12,345회', now: now), '조회수 1.2만');
    expect(
      formatVideoMetadata('조회수 1.2천회', now: now, viewsPrefix: '▷'),
      '▷1200',
    );
    expect(
      formatVideoMetadata(
        '33만',
        now: now,
        viewsPrefix: '▷',
        allowBareViews: true,
      ),
      '▷33만',
    );
    expect(
      formatVideoMetadata(
        '1.2M',
        now: now,
        viewsPrefix: '▷',
        allowBareViews: true,
      ),
      '▷120만',
    );
    expect(formatVideoMetadata('1234', now: now), '1234');
    expect(formatVideoMetadata('5,593,631 Views', now: now), '조회수 559.3만');
    expect(
      formatVideoMetadata('900K views', now: now, viewsPrefix: '▷'),
      '▷90만',
    );
    expect(formatVideoMetadata('2025-02-06T11:59:57Z', now: now), '3초 전');
    expect(formatVideoMetadata('2025-02-06T11:57:31Z', now: now), '2분 전');
    expect(formatVideoMetadata('2025 Feb 3', now: now), '3일 전');
    expect(formatVideoMetadata('2024-02-06', now: now), '1년 전');
    expect(formatVideoMetadata('2024-11-06', now: now), '3개월 전');
    expect(formatVideoMetadata('2 hours ago', now: now), '2시간 전');
    expect(formatVideoMetadata('48K Likes', now: now), '48K Likes');
  });

  test('Backend bridge returns 0.19.1 and enforces .rm rules', () {
    final core = NativeReplicaMusicCore.openOrFallback();
    expect(core.coreVersion, '0.19.1');
    expect(core.isReplicaPlaylist('Chill.rm'), isTrue);
    expect(core.isReplicaPlaylist('Chill'), isFalse);
    expect(core.toRemotePlaylistTitle('Chill'), 'Chill.rm');
    expect(core.toDisplayPlaylistTitle('Chill.rm'), 'Chill');
    expect(core.toDisplayPlaylistTitle('Drive.1795747025.rm'), 'Drive');
    expect(core.toDisplayPlaylistTitle('History.OO의 폴드8.rm'), 'OO의 폴드8');
  });

  testWidgets(
    'App startup does not check updates and Settings manual check prompts when newer release exists',
    (tester) async {
      await tester.pumpWidget(
        ReplicaMusicApp(jsonStore: TestJsonStore(), core: _FakeUpdateCore()),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('update-available-dialog')), findsNothing);

      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      if (find
          .byKey(const Key('my-page-settings-button'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.byKey(const Key('my-page-settings-button')));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-app-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('업데이트 확인'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('update-available-dialog')), findsOneWidget);
      expect(find.text('새 버전 v0.16.2 출시'), findsOneWidget);
      expect(find.byKey(const Key('update-confirm-button')), findsOneWidget);
      final updateRect = tester.getRect(
        find.byKey(const Key('update-available-dialog')),
      );
      expect(updateRect.center.dx, 600.0);
    },
  );

  testWidgets(
    'Update download dialog renders determinate percent progress bar',
    (tester) async {
      final core = _FakeUpdateCore();
      final completer = Completer<Map<String, dynamic>>();
      core.downloadCompleter = completer;

      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeMediaAdapters(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      if (find
          .byKey(const Key('my-page-settings-button'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.byKey(const Key('my-page-settings-button')));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-app-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('업데이트 확인'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('update-confirm-button')));
      await tester.pump();

      expect(find.byKey(const Key('update-progress-dialog')), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);

      core.mockProgress = const UpdateDownloadProgress(
        downloadedBytes: 20 * 1024 * 1024,
        totalBytes: 40 * 1024 * 1024,
      );
      await tester.pump(const Duration(milliseconds: 200));

      final indicator = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('update-progress-bar')),
      );
      expect(indicator.value, closeTo(0.5, 0.01));
      expect(find.text('50%'), findsOneWidget);

      await tester.tap(find.byKey(const Key('update-cancel-button')));
      await tester.pumpAndSettle();

      expect(core.cancelCalled, isTrue);
      expect(find.byKey(const Key('update-progress-dialog')), findsNothing);
      expect(find.byKey(const Key('floating-toast')), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'Library places add button in header and hides .rm suffix on creation',
    (tester) async {
      final core = NativeReplicaMusicCore.openOrFallback();
      await tester.pumpWidget(
        ReplicaMusicApp(jsonStore: TestJsonStore(), core: core),
      );
      await tester.pumpAndSettle();

      expect(find.text('음악'), findsWidgets);
      expect(find.byKey(const Key('playlist-tile-all-songs')), findsOneWidget);
      expect(find.byKey(const Key('playlist-more-all-songs')), findsOneWidget);
      expect(find.text('저장된 곡'), findsOneWidget);

      await tester.tap(find.byKey(const Key('playlist-more-all-songs')));
      await tester.pumpAndSettle();
      expect(find.text('재생'), findsOneWidget);
      expect(find.text('랜덤 재생'), findsOneWidget);
      expect(find.text('다운로드'), findsNothing);
      expect(find.text('음악 재생목록 삭제'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('header-more-button')), findsNothing);
      expect(find.byKey(const Key('create-playlist-button')), findsOneWidget);
      expect(
        find.byKey(const Key('library-refresh-indicator')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('create-playlist-button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('create-playlist-input')),
        'Morning Walk',
      );
      await tester.tap(find.byKey(const Key('create-playlist-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('Morning Walk'), findsWidgets);
      expect(find.text('Morning Walk.rm'), findsNothing);

      await tester.tap(find.byKey(const Key('playlists-shelf-more-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('all-playlists-page')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pump();
      expect(find.byKey(const Key('search-input')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.music_note_outlined));
      await tester.pump();
      expect(find.byKey(const Key('all-playlists-page')), findsOneWidget);
      expect(find.text('재생목록'), findsOneWidget);
      expect(find.text('Morning Walk'), findsOneWidget);
      expect(find.byKey(const Key('playlist-more-all-songs')), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('all-playlists-item-__local_all_songs__')),
      );
      final detailTitle = find.byKey(const Key('detail-playlist-title'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 55));
      final enteringDetailX = tester.getTopLeft(detailTitle).dx;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(detailTitle).dx, lessThan(enteringDetailX));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('all-playlists-page')), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('bottom-nav-bar')),
          matching: find.byIcon(Icons.music_note_rounded),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('all-playlists-page')), findsNothing);
      expect(
        find.byKey(const Key('library-refresh-indicator')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Tab titles scroll away while the library add button stays reachable',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 360);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: NativeReplicaMusicCore.openOrFallback(),
        ),
      );
      await tester.pumpAndSettle();
      final add = find.byKey(const Key('create-playlist-button'));
      final original = tester.getTopLeft(add);
      final library = find
          .descendant(
            of: find.byKey(const Key('library-refresh-indicator')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.drag(library, const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('tab-header-음악')).hitTestable(),
        findsNothing,
      );
      expect(tester.getTopLeft(add), original);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('create-playlist-input')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      if (find
          .byKey(const Key('my-page-settings-button'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.byKey(const Key('my-page-settings-button')));
      }
      await tester.pumpAndSettle();
      final settings = find
          .descendant(
            of: find.byKey(const Key('settings-pane')),
            matching: find.byType(Scrollable),
          )
          .first;
      tester.view.physicalSize = const Size(360, 280);
      await tester.pumpAndSettle();
      await tester.drag(settings, const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('tab-header-설정')).hitTestable(),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Tabs switch immediately and settings changes require confirmation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 850);
      addTearDown(tester.view.reset);
      final core = NativeReplicaMusicCore.openOrFallback();
      await tester.pumpWidget(
        ReplicaMusicApp(jsonStore: TestJsonStore(), core: core),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.resizeToAvoidBottomInset, isFalse);

      final navBar = find.byKey(const Key('bottom-nav-bar'));
      final setX = tester
          .getCenter(
            find.descendant(
              of: navBar,
              matching: find.byKey(const Key('dock-my-page-button')),
            ),
          )
          .dx;
      final libX = tester
          .getCenter(
            find.descendant(of: navBar, matching: find.byTooltip('음악')),
          )
          .dx;
      final searchX = tester
          .getCenter(
            find.descendant(of: navBar, matching: find.byTooltip('검색')),
          )
          .dx;
      expect(
        find.descendant(of: navBar, matching: find.text('홈')),
        findsNothing,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('음악')),
        findsNothing,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('구독')),
        findsNothing,
      );
      expect(
        find.descendant(of: navBar, matching: find.text('검색')),
        findsNothing,
      );
      expect(tester.getSize(navBar).height, 52);
      expect(setX, lessThan(libX));
      expect(libX, lessThan(searchX));

      await tester.fling(
        find.byKey(const Key('library-refresh-indicator')),
        const Offset(400, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('library-refresh-indicator')),
        findsOneWidget,
      );

      await tester.fling(
        find.byKey(const Key('library-refresh-indicator')),
        const Offset(-400, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search-input')), findsNothing);
      expect(
        find.byKey(const Key('library-refresh-indicator')),
        findsOneWidget,
      );

      await tester.drag(navBar, const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search-input')), findsNothing);

      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pump();
      final searchInput = find.byKey(const Key('search-input'));
      final searchRect = tester.getRect(searchInput);
      await tester.pumpAndSettle();
      expect(tester.getRect(searchInput), searchRect);

      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pump();
      expect(find.byKey(const Key('my-page')), findsOneWidget);
      if (find
          .byKey(const Key('my-page-settings-button'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.byKey(const Key('my-page-settings-button')));
      }
      await tester.pumpAndSettle();
      final settingsPane = find.byKey(const Key('settings-pane'));
      expect(tester.getTopLeft(settingsPane).dx, 0);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings-pane')), findsOneWidget);
      expect(find.byKey(const Key('settings-account-tile')), findsNothing);
      expect(find.text('동기화'), findsNothing);
      expect(find.text('로그아웃'), findsNothing);
      expect(find.byKey(const Key('settings-app-category')), findsOneWidget);
      expect(
        find.byKey(const Key('settings-storage-category')),
        findsOneWidget,
      );
      expect(find.byType(Divider), findsNothing);
      await tester.tap(find.byKey(const Key('settings-display-category')));
      await tester.pumpAndSettle();
      MaterialApp readApp() =>
          tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(readApp().themeMode, ThemeMode.system);

      await tester.ensureVisible(find.byKey(const Key('settings-theme-row')));
      await tester.tap(find.byKey(const Key('settings-theme-row')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('theme-picker-dialog')), findsOneWidget);
      await tester.tap(find.text('밝은 테마'));
      await tester.pumpAndSettle();
      expect(readApp().themeMode, ThemeMode.system);
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(readApp().themeMode, ThemeMode.light);

      await tester.tap(find.byKey(const Key('settings-theme-row')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('어두운 테마'));
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(readApp().themeMode, ThemeMode.light);

      expect(find.byKey(const Key('settings-history-max-row')), findsNothing);
      expect(find.byKey(const Key('settings-sync-policy-row')), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-storage-category')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('settings-unused-days-row')),
      );
      expect(find.byKey(const Key('settings-unused-days-row')), findsOneWidget);
      expect(find.byKey(const Key('settings-max-storage-row')), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings-max-storage-row')));
      await tester.pumpAndSettle();
      final storagePicker = find.byKey(const Key('max-storage-picker-dialog'));
      expect(storagePicker, findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      final storageScroll = find.descendant(
        of: storagePicker,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('8 GB'),
        100,
        scrollable: storageScroll,
      );
      await tester.tap(find.text('8 GB'));
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(find.textContaining('8 GB'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-max-storage-row')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('1024 GB'),
        120,
        scrollable: find.descendant(
          of: storagePicker,
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('1024 GB'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('제한 없음'),
        -120,
        scrollable: find.descendant(
          of: storagePicker,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.text('제한 없음'));
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(find.textContaining('제한 없음'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search-input')), findsOneWidget);
      expect(find.byKey(const Key('search-clear-button')), findsNothing);
      await tester.enterText(find.byKey(const Key('search-input')), 'hello');
      await tester.pump();
      expect(find.byKey(const Key('search-clear-button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('search-clear-button')));
      await tester.pump();
      expect(find.byKey(const Key('search-clear-button')), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('search-input')))
            .controller
            ?.text,
        isEmpty,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('library-refresh-indicator')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      if (find
          .byKey(const Key('my-page-settings-button'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.byKey(const Key('my-page-settings-button')));
      }
      await tester.pumpAndSettle();
      if (find
          .byKey(const Key('settings-storage-page'))
          .evaluate()
          .isNotEmpty) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(find.byKey(const Key('settings-advanced-row')), findsNothing);
      await tester.tap(find.byKey(const Key('settings-storage-category')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('settings-unused-days-row')),
      );
      await tester.tap(find.byKey(const Key('settings-unused-days-row')));
      await tester.pumpAndSettle();

      final picker = find.byKey(const Key('unused-days-picker-dialog'));
      expect(find.byType(Dialog), findsNothing);
      expect(
        find.byKey(const ValueKey('replica-window-action-divider-1')),
        findsOneWidget,
      );
      final pickerRect = tester.getRect(picker);
      final screenHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(pickerRect.bottom, closeTo(screenHeight - 12, 2));
      expect(pickerRect.center.dx, closeTo(200, 2));
      final confirmPosition = tester.getCenter(find.text('확인'));
      final scrollBody = find.descendant(
        of: picker,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('180일 이상'),
        100,
        scrollable: scrollBody,
      );
      expect(tester.getCenter(find.text('확인')), confirmPosition);
      final cancelPosition = tester.getCenter(find.text('취소'));
      expect(cancelPosition.dx, lessThan(confirmPosition.dx));
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Fold 8 four screen states render single-column layout and side-by-side landscape docks',
    (tester) async {
      final dataDir = Directory.systemTemp.createTempSync('replica-fold-test-');
      addTearDown(() => dataDir.deleteSync(recursive: true));
      final adapters = _FakeMediaAdapters(
        dataDir: dataDir.path,
        isFoldable: true,
      );
      const foldStates = <(String, Size, bool)>[
        ('cover-portrait', Size(360, 840), false),
        ('cover-landscape', Size(840, 360), true),
        ('unfolded-portrait', Size(710, 840), false),
        ('unfolded-landscape', Size(840, 710), true),
      ];

      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      tester.view.physicalSize = const Size(840, 710);
      final jsonStore = TestJsonStore(persistWrites: true);
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: jsonStore,
          core: _FakeMediaCore(),
          adapters: adapters,
          audioEngine: _FakeAudioEngine(),
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('unfolded-now-playing-pane')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('now-playing-empty-pane')), findsOneWidget);
      expect(find.byKey(const Key('mini-player')), findsNothing);
      final initialLeftPane = tester.getRect(
        find.byKey(const Key('unfolded-now-playing-pane')),
      );
      expect(initialLeftPane.left, 0);
      expect(
        tester.getRect(find.byKey(const Key('bottom-nav-bar'))).left,
        greaterThan(initialLeftPane.right),
      );

      await tester.fling(
        find.byKey(const Key('unfolded-now-playing-pane')),
        const Offset(260, 0),
        900,
      );
      await tester.pumpAndSettle();
      final pane = find.byKey(const Key('unfolded-now-playing-pane'));
      expect(tester.getRect(pane), initialLeftPane);

      await tester.drag(
        find.byKey(const Key('library-refresh-indicator')),
        const Offset(100, 0),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(pane), initialLeftPane);

      final dock = find.byKey(const Key('bottom-nav-bar'));
      await tester.fling(dock, const Offset(-160, 0), 900);
      await tester.pumpAndSettle();
      expect(tester.getRect(pane).right, tester.view.physicalSize.width);
      expect(find.byKey(const Key('search-input')), findsNothing);
      await tester.fling(dock, const Offset(160, 0), 900);
      await tester.pumpAndSettle();
      expect(tester.getRect(pane), initialLeftPane);

      final handle = find.byKey(const Key('split-divider-handle'));
      expect(handle, findsOneWidget);
      expect(initialLeftPane.width, closeTo(840 - 8 - 400, 1));
      final resize = await tester.startGesture(tester.getCenter(handle));
      await resize.moveBy(const Offset(-20, 0));
      await tester.pump();
      final appDuringResize = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      await resize.moveBy(const Offset(-20, 0));
      await tester.pump();
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)),
        same(appDuringResize),
      );
      expect(
        tester.getRect(pane).width,
        closeTo(initialLeftPane.width - 40, 1),
      );
      await resize.up();
      await tester.pumpAndSettle();
      expect(
        tester.getRect(pane).width,
        closeTo(initialLeftPane.width - 40, 1),
      );
      final savedSettings = jsonDecode(
        File('${dataDir.path}/app_settings.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(
        (savedSettings['split_workspace_width'] as num).toDouble(),
        closeTo(440, 1),
      );

      tester.view.physicalSize = foldStates.first.$2;
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('First Track'));
      await tester.pumpAndSettle();

      for (final (label, size, expectSideBySide) in foldStates) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final navRect = tester.getRect(find.byKey(const Key('bottom-nav-bar')));
        expect(navRect.height, 52);
        if (label == 'unfolded-landscape') {
          expect(
            find.byKey(const Key('unfolded-now-playing-pane')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('now-playing-sheet')), findsOneWidget);
          expect(find.byKey(const Key('mini-player')), findsNothing);
          final coverRect = tester.getRect(
            find.byKey(const Key('now-playing-cover')),
          );
          final paneRect = tester.getRect(
            find.byKey(const Key('unfolded-now-playing-pane')),
          );
          expect(paneRect.left, 0);
          expect(coverRect.width, closeTo(paneRect.width, 0.5));
          expect(coverRect.height, closeTo(coverRect.width, 0.5));
          expect(coverRect.top, closeTo(paneRect.top, 0.5));
        } else {
          expect(
            find.byKey(const Key('unfolded-now-playing-pane')),
            findsNothing,
          );
          final playerRect = tester.getRect(
            find.byKey(const Key('mini-player')),
          );
          expect(navRect.height, playerRect.height);
          if (expectSideBySide) {
            expect(navRect.top, playerRect.top);
            expect(navRect.right, lessThan(playerRect.left));
          } else {
            expect(playerRect.bottom, lessThan(navRect.top));
          }
          final cover = find.byKey(const Key('now-playing-cover'));
          await tester.tap(find.byKey(const Key('mini-player-open-sheet')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.getTopLeft(cover).dy, greaterThan(0));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final coverRect = tester.getRect(cover);
          expect(coverRect.width, closeTo(coverRect.height, 0.5));
          expect(coverRect.top, closeTo(0.0, 0.5));
          expect(coverRect.left, closeTo(0.0, 0.5));
          await tester.binding.handlePopRoute();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.getTopLeft(cover).dy, greaterThan(0));
          await tester.pumpAndSettle();
        }
        expect(find.byType(NavigationRail), findsNothing);
      }

      tester.view.physicalSize = foldStates.first.$2;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mini-player-open-sheet')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('now-playing-sheet')), findsOneWidget);
      expect(find.byKey(const Key('now-playing-title')), findsOneWidget);

      for (final (label, size, _) in foldStates) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('now-playing-sheet')), findsOneWidget);
        if (label == 'unfolded-landscape') {
          expect(
            find.byKey(const Key('unfolded-now-playing-pane')),
            findsOneWidget,
          );
        } else {
          expect(
            find.byKey(const Key('unfolded-now-playing-pane')),
            findsNothing,
          );
        }
      }
    },
  );

  testWidgets(
    'Playback handles circular queue, smart previous restart, and media controls',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);

      final adapters = _FakeMediaAdapters();
      final engine = _FakeAudioEngine();
      final handler = ReplicaAudioServiceHandler();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: _FakeMediaCore(),
          adapters: adapters,
          audioEngine: engine,
          audioServiceHandler: handler,
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail-playlist-summary')), findsOneWidget);
      expect(find.text('2곡 · 00:07:30'), findsOneWidget);

      await tester.tap(find.text('First Track'));
      await tester.pumpAndSettle();

      expect(engine.loadedPaths.length, 1);
      expect(engine.loadedPaths.last, contains('track-1.m4a'));
      expect(handler.mediaItem.value?.title, 'First Track');
      expect(handler.mediaItem.value?.artist, 'Artist One');
      expect(find.byKey(const Key('mini-player')), findsOneWidget);
      expect(find.byKey(const Key('playback-progress-bar')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('mini-player-toggle')),
          matching: find.byIcon(Icons.pause_rounded),
        ),
        findsOneWidget,
      );

      engine.emitPlaying(false);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('mini-player-toggle')),
          matching: find.byIcon(Icons.play_arrow_rounded),
        ),
        findsOneWidget,
      );

      await handler.skipToNext();
      await tester.pumpAndSettle();

      expect(engine.loadedPaths.length, 2);
      expect(engine.loadedPaths.last, contains('track-2.m4a'));
      expect(handler.mediaItem.value?.title, 'Second Track');

      engine.emitPosition(const Duration(seconds: 12));
      await tester.pump();
      await handler.skipToPrevious();
      await tester.pumpAndSettle();

      expect(engine.loadedPaths.length, 2);
      expect(engine.seekCalls.last, Duration.zero);
      expect(handler.mediaItem.value?.title, 'Second Track');

      await handler.skipToPrevious();
      await tester.pumpAndSettle();

      expect(engine.loadedPaths.length, 3);
      expect(engine.loadedPaths.last, contains('track-1.m4a'));

      engine.emitCompleted();
      await tester.pumpAndSettle();

      expect(engine.loadedPaths.length, 4);
      expect(engine.loadedPaths.last, contains('track-2.m4a'));

      await tester.fling(
        find.byKey(const Key('mini-player')),
        const Offset(0, -240),
        800,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('now-playing-sheet')), findsNothing);

      await tester.tap(find.byKey(const Key('mini-player')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('now-playing-sheet')), findsOneWidget);
      expect(
        find.byKey(const Key('now-playing-shuffle-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('now-playing-repeat-button')),
        findsOneWidget,
      );
      expect(find.text('다운로드됨'), findsNothing);
      expect(
        find.byKey(const Key('now-playing-scroll-queue-indicator')),
        findsNothing,
      );
      expect(find.byKey(const Key('now-playing-queue-header')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('now-playing-sheet')),
          matching: find.text('음악 재생목록'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('now-playing-queue-summary')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('now-playing-queue-summary')))
            .data,
        '2곡 · 00:07:30',
      );
      final queueHeaderRect = tester.getRect(
        find.byKey(const Key('now-playing-queue-header')),
      );
      expect(queueHeaderRect.top, lessThan(840));
      expect(queueHeaderRect.bottom, lessThan(840));
      final firstQueueItemRect = tester.getRect(
        find.byKey(const Key('now-playing-queue-item-0')),
      );
      expect(firstQueueItemRect.top, lessThan(840));
      expect(firstQueueItemRect.bottom, greaterThan(840));

      await tester.tap(find.byKey(const Key('now-playing-repeat-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('now-playing-shuffle-button')));
      await tester.pumpAndSettle();

      engine.emitCompleted();
      await tester.pumpAndSettle();
      expect(engine.loadedPaths.length, 5);
      expect(engine.loadedPaths.last, contains('track-1.m4a'));
    },
  );

  testWidgets(
    'Settings error log sheet lists logs newest-first and shares selected log',
    (tester) async {
      final adapters = _FakeMediaAdapters();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: _FakeUpdateCore(),
          adapters: adapters,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      if (find
          .byKey(const Key('my-page-settings-button'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.byKey(const Key('my-page-settings-button')));
      }
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings-app-category')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-error-log-tile')), findsOneWidget);
      expect(find.text('오류 로그 다운로드'), findsOneWidget);
      expect(find.text('오류 로그 GitHub 보고'), findsNothing);

      await tester.tap(find.byKey(const Key('settings-error-log-tile')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('error-log-sheet')), findsOneWidget);
      final dialogRect = tester.getRect(
        find.byKey(const Key('error-log-sheet')),
      );
      expect(dialogRect.center.dx, 600.0);
      final newestY = tester.getTopLeft(find.text('Newest Error')).dy;
      final olderY = tester.getTopLeft(find.text('Older Error')).dy;
      expect(newestY, lessThan(olderY));

      await tester.tap(find.byKey(const Key('error-log-share-0')));
      await tester.pumpAndSettle();

      expect(adapters.sharedSubjects, ['Newest Error']);
      expect(adapters.sharedPaths.first, endsWith('.txt'));
    },
  );

  testWidgets(
    'History migrates more than 100 cached tracks and stays local after playback',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync('replica-history-');
      addTearDown(() => directory.deleteSync(recursive: true));
      final cache = File(
        '${directory.path}${Platform.pathSeparator}playlists_cache.json',
      );
      cache.writeAsStringSync(
        jsonEncode([
          {
            'id': 'PL_HISTORY_REMOTE',
            'remote_title': 'History.MyFold8.rm',
            'is_remote': true,
            'tracks': [
              for (var index = 0; index < 110; index++)
                {
                  'video_id': 'legacy-$index',
                  'title': 'Legacy $index',
                  'file_path': 'old.m4a',
                  'set_video_id': 'remote-id',
                },
            ],
          },
        ]),
      );
      final adapters = _FakeLoggedInAdapters(dataDir: directory.path);
      final core = _FakeHistoryCore();
      final handler = ReplicaAudioServiceHandler();

      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(persistWrites: true),
          core: core,
          adapters: adapters,
          audioEngine: _FakeAudioEngine(),
          audioServiceHandler: handler,
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library-history-shelf')), findsNothing);
      expect(find.text('기록'), findsOneWidget);
      expect(find.text('OfficePC'), findsNothing);
      final historyTile = find.byKey(const Key('playlist-tile-history'));
      final savedTile = find.byKey(const Key('playlist-tile-all-songs'));
      expect(
        tester.getTopLeft(historyTile).dx,
        lessThan(tester.getTopLeft(savedTile).dx),
      );
      await tester.tap(savedTile);
      await tester.pumpAndSettle();
      await tester.tap(find.text('First Track'));
      await tester.pumpAndSettle();
      await handler.skipToNext();
      await tester.pumpAndSettle();
      await handler.skipToPrevious();
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(historyTile);
      await tester.pumpAndSettle();
      expect(find.textContaining('112곡'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const Key('track-tile-track-1'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('track-tile-track-2'))).dy,
        ),
      );
      expect(core.historyRequests, isEmpty);
      expect(core.playlistTrackFetchCount, 0);

      await tester.runAsync(() async {
        final deadline = DateTime.now().add(const Duration(seconds: 3));
        while (true) {
          await tester.pump();
          String? snapshot;
          try {
            snapshot = cache.readAsStringSync();
          } on FileSystemException {
            snapshot = null;
          }
          if (snapshot != null) {
            final playlists = jsonDecode(snapshot) as List<dynamic>;
            final saved = playlists.first as Map<String, dynamic>;
            final tracks = saved['tracks'] as List<dynamic>;
            if (saved['id'] == '__local_history_rm__' &&
                tracks.length == 112 &&
                tracks.first['video_id'] == 'track-1') {
              expect(saved['is_remote'], isFalse);
              expect(tracks[2]['file_path'], isNull);
              expect(tracks[2]['set_video_id'], isNull);
              break;
            }
          }
          if (DateTime.now().isAfter(deadline)) {
            fail('로컬 음악 기록 캐시가 저장되지 않았습니다.');
          }
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Track menu supports play-next insertion and add-to-queue end', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 840);
    addTearDown(tester.view.reset);

    final adapters = _FakeLoggedInAdapters();
    final core = _FakeThreeTrackCore();
    final engine = _FakeAudioEngine();
    final handler = ReplicaAudioServiceHandler();

    await tester.pumpWidget(
      ReplicaMusicApp(
        jsonStore: TestJsonStore(),
        core: core,
        adapters: adapters,
        audioEngine: engine,
        audioServiceHandler: handler,
        fileExistsOverride: (_) => true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('First Track'));
    await tester.pumpAndSettle();
    expect(engine.loadedPaths.last, contains('track-1.m4a'));

    await tester.ensureVisible(find.byKey(const Key('track-more-track-3')));
    await tester.tap(find.byKey(const Key('track-more-track-3')));
    await tester.pumpAndSettle();
    expect(find.text('영상 재생'), findsOneWidget);
    expect(find.text('다음에 재생'), findsOneWidget);
    expect(find.text('현재 음악 재생목록에 추가'), findsOneWidget);
    await tester.tap(find.text('다음에 재생'));
    await tester.pumpAndSettle();

    await handler.skipToNext();
    await tester.pumpAndSettle();
    expect(engine.loadedPaths.last, contains('track-3.m4a'));

    await tester.ensureVisible(find.byKey(const Key('track-more-track-1')));
    await tester.tap(find.byKey(const Key('track-more-track-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('현재 음악 재생목록에 추가'));
    await tester.pumpAndSettle();

    await handler.skipToNext();
    await tester.pumpAndSettle();
    expect(engine.loadedPaths.last, contains('track-2.m4a'));

    await handler.skipToNext();
    await tester.pumpAndSettle();
    expect(engine.loadedPaths.last, contains('track-1.m4a'));
  });

  testWidgets(
    'Home and search use wide video cards, load next pages and return to top on reselect',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final core = _FakeVideoFeedCore();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeMediaAdapters(),
          audioEngine: _FakeAudioEngine(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getCenter(find.byIcon(Icons.home_outlined)).dx,
        lessThan(tester.getCenter(find.byIcon(Icons.music_note_rounded)).dx),
      );
      await tester.tap(find.byIcon(Icons.home_outlined));
      await tester.pumpAndSettle();
      final homeList = find.byKey(const Key('home-video-feed'));
      final first = find.byKey(const ValueKey('video-thumbnail-home0000001'));
      final clip = tester.widget<ClipRRect>(
        find.ancestor(of: first, matching: find.byType(ClipRRect)).first,
      );
      expect(clip.borderRadius, BorderRadius.circular(5));
      expect(tester.getSize(first).width, 360);
      expect(tester.getSize(first).aspectRatio, closeTo(16 / 9, 0.001));
      expect(
        find.byKey(const ValueKey('video-avatar-home0000001')),
        findsOneWidget,
      );
      expect(core.channelRequests, ['/channel/UC0001']);
      expect(find.text('1.2만'), findsWidgets);
      expect(find.textContaining('3일 전', findRichText: true), findsWidgets);
      expect(
        find.byKey(const ValueKey('video-views-icon-home0000001')),
        findsOneWidget,
      );
      expect(find.text('5:29'), findsWidgets);
      expect(core.requests, [('home_feed', null)]);
      final homeScroll = find.descendant(
        of: homeList,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('홈 다음 영상'),
        500,
        scrollable: homeScroll,
      );
      await tester.pumpAndSettle();
      expect(
        core.requests.where((request) => request == ('home_feed', 'home-next')),
        hasLength(1),
      );
      expect(
        find.byKey(const ValueKey('tab-header-홈')).hitTestable(),
        findsNothing,
      );
      await tester.tap(find.byIcon(Icons.home_rounded));
      await tester.pumpAndSettle();
      expect(tester.state<ScrollableState>(homeScroll).position.pixels, 0);
      await tester.tap(find.byIcon(Icons.home_rounded));
      await tester.pump();
      expect(tester.state<ScrollableState>(homeScroll).position.pixels, 0);

      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('search-input')), '검색어');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final searchList = find.byKey(const Key('search-video-feed'));
      final searchScroll = find
          .descendant(of: searchList, matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(
        find.text('검색 다음 영상'),
        500,
        scrollable: searchScroll,
      );
      await tester.pumpAndSettle();
      expect(
        core.requests.where((request) => request == ('search', 'search-next')),
        hasLength(1),
      );
      expect(
        find.byKey(const ValueKey('tab-header-검색')).hitTestable(),
        findsNothing,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('bottom-nav-bar')),
          matching: find.byIcon(Icons.search_rounded),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.state<ScrollableState>(searchScroll).position.pixels, 0);
    },
  );

  testWidgets(
    'Video stays in one surface across PiP and split panes alongside the music dock',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final core = _FakeSearchVideoCore();
      final engine = _FakeAudioEngine();
      final handler = ReplicaAudioServiceHandler();

      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: _FakeLoggedInAdapters(),
          audioEngine: engine,
          audioServiceHandler: handler,
          fileExistsOverride: (_) => true,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('First Track'));
      await tester.pumpAndSettle();
      expect(handler.playbackState.value.playing, isTrue);
      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('search-input')), 'demo');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final dock = find.byKey(const Key('mini-player'));
      final cover = find.byKey(const Key('mini-player-cover'));
      final next = find.byKey(const Key('mini-player-next'));
      final play = find.byKey(const Key('mini-player-toggle'));
      final fullCoverOffset =
          tester.getTopLeft(cover) - tester.getTopLeft(dock);
      final fullButtonGap =
          tester.getRect(next).left - tester.getRect(play).right;
      final fullRightInset =
          tester.getRect(dock).right - tester.getRect(next).right;
      await tester.tap(find.text('Search Video'));
      await tester.pumpAndSettle();

      final pane = find.byKey(const Key('video-watch-pane'));
      final pip = find.byKey(const Key('video-pip'));
      final music = find.byKey(const Key('mini-player'));
      final surface = tester.element(find.byType(InlineVideoSurface));
      expect(pane, findsOneWidget);
      expect(handler.playbackState.value.playing, isFalse);
      expect(engine.loadedPaths.single, contains('track-1.m4a'));
      expect(
        find.descendant(of: pane, matching: find.text('Artist')),
        findsWidgets,
      );
      expect(find.textContaining('조회수 1.2만'), findsOneWidget);
      expect(find.textContaining('2일 전'), findsOneWidget);
      final zone = find.byKey(const Key('video-surface-tap'));
      final seekRect = tester.getRect(
        find.byKey(const Key('video-seek-slider')),
      );
      expect(seekRect.height, 30);
      expect(seekRect.center.dy, tester.getRect(zone).bottom);
      expect(
        tester.getRect(find.byKey(const Key('video-subscription'))).top -
            tester.getRect(find.byKey(const Key('video-title'))).bottom,
        inInclusiveRange(20, 48),
      );
      for (final size in [
        const Size(360, 840),
        const Size(840, 360),
        const Size(710, 840),
        const Size(840, 710),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        if (size == const Size(840, 710)) {
          await tester.dragFrom(
            tester.getRect(zone).centerLeft + const Offset(48, 0),
            const Offset(0, 110),
          );
          await tester.pumpAndSettle();
          expect(pane, findsOneWidget);
        }
        for (final dx in [-180.0, 180.0]) {
          await tester.flingFrom(
            tester.getRect(zone).centerLeft + const Offset(48, 0),
            Offset(dx, 0),
            900,
          );
          await tester.pumpAndSettle();
          expect(pane, findsOneWidget);
          expect(
            tester.element(find.byType(InlineVideoSurface)),
            same(surface),
          );
          expect(tester.takeException(), isNull);
        }
      }
      tester.view.physicalSize = const Size(360, 840);
      await tester.pumpAndSettle();
      expect(find.byTooltip('영상 재생'), findsOneWidget);
      await tester.tapAt(tester.getRect(zone).centerLeft + const Offset(48, 0));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byTooltip('영상 재생'), findsNothing);
      await tester.tapAt(tester.getRect(zone).centerLeft + const Offset(48, 0));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byTooltip('영상 재생'), findsOneWidget);
      await tester.tap(find.byTooltip('전체화면'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('fullscreen-video')), findsOneWidget);
      expect(tester.element(find.byType(InlineVideoSurface)), same(surface));
      await tester.tap(find.byTooltip('전체화면 닫기'));
      await tester.pumpAndSettle();
      expect(pane, findsOneWidget);
      expect(tester.element(find.byType(InlineVideoSurface)), same(surface));
      expect(find.textContaining('Fixture comment'), findsOneWidget);
      await tester.tap(find.byKey(const Key('video-title')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('video-description-panel')), findsNothing);
      final detailButton = find.descendant(
        of: pane,
        matching: find.text('더보기'),
      );
      await tester.tap(detailButton);
      await tester.pumpAndSettle();
      expect(find.text('Sample description #example'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(pane, findsOneWidget);
      expect(find.byKey(const Key('video-description-panel')), findsNothing);

      await tester.tap(find.byKey(const Key('video-comments-open')));
      await tester.pumpAndSettle();
      for (final size in [
        const Size(840, 360),
        const Size(710, 840),
        const Size(840, 710),
        const Size(360, 840),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('video-comments-panel')), findsOneWidget);
        if (size == const Size(840, 360)) {
          expect(
            find.byKey(const Key('video-panel-side-by-side')),
            findsOneWidget,
          );
          expect(
            tester
                .getSize(find.byKey(const Key('video-comments-panel')))
                .height,
            greaterThan(300),
          );
        }
        expect(tester.takeException(), isNull);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('좋아요'));
      await tester.tap(find.byKey(const Key('video-subscription')));
      await tester.pumpAndSettle();
      expect(core.videoActions, ['rate_video', 'subscribe_video_channel']);
      expect(find.text('구독 취소'), findsOneWidget);

      await tester.tapAt(tester.getRect(zone).centerLeft + const Offset(48, 0));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.dragFrom(tester.getCenter(zone), const Offset(0, 110));
      await tester.pumpAndSettle();
      expect(pane, findsNothing);
      expect(pip, findsOneWidget);
      expect(tester.getSize(cover), const Size.square(40));
      expect(
        tester.getTopLeft(cover) - tester.getTopLeft(dock),
        offsetMoreOrLessEquals(fullCoverOffset, epsilon: 0.01),
      );
      expect(
        tester.getRect(next).left - tester.getRect(play).right,
        closeTo(fullButtonGap, 0.01),
      );
      expect(
        tester.getRect(dock).right - tester.getRect(next).right,
        closeTo(fullRightInset, 0.01),
      );
      final pipPlay = tester.getCenter(find.byTooltip('PiP 재생'));
      final pipClose = tester.getCenter(find.byTooltip('PiP 닫기'));
      expect(pipPlay.dx, lessThan(tester.getCenter(pip).dx));
      expect(pipClose.dx, greaterThan(tester.getCenter(pip).dx));
      expect(pipPlay.dy, pipClose.dy);
      expect(tester.element(find.byType(InlineVideoSurface)), same(surface));
      expect(tester.getSize(music).width, closeTo(186, 0.5));
      expect(
        find.descendant(of: music, matching: find.byType(Text)),
        findsNothing,
      );
      expect(tester.getSize(pip).aspectRatio, closeTo(16 / 9, 0.001));
      expect(
        tester.getTopLeft(pip).dx,
        greaterThan(tester.getTopLeft(music).dx),
      );
      expect(find.byKey(const Key('mini-player-toggle')), findsOneWidget);
      expect(find.byKey(const Key('mini-player-next')), findsOneWidget);
      expect(find.byKey(const Key('mini-player-previous')), findsOneWidget);

      final pipPlayback = tester.widget<PlayerCircleButton>(
        find.byWidgetPredicate(
          (widget) =>
              widget is PlayerCircleButton && widget.tooltip == 'PiP 재생',
        ),
      );
      expect(pipPlayback.onMedia, isTrue);
      expect(pipPlayback.mediaOpacity, .205);
      expect(find.byType(BackdropFilter), findsNothing);
      final pipCloseButton = tester.widget<IconButton>(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'PiP 닫기',
        ),
      );
      expect(
        pipCloseButton.style!.backgroundColor!.resolve({})!.a,
        closeTo(.27, .005),
      );
      final navigation = find.byKey(const Key('bottom-nav-bar'));
      final profile = find.byKey(const Key('dock-my-page-button'));
      final navigationRect = tester.getRect(navigation);
      final profileRect = tester.getRect(profile);
      final musicRect = tester.getRect(music);
      final pipRect = tester.getRect(pip);

      void expectFixedNavigation() {
        expect(tester.getRect(navigation), navigationRect);
        expect(tester.getRect(profile), profileRect);
      }

      await tester.tap(pip);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expectFixedNavigation();
      expect(tester.getRect(music), musicRect);
      expect(tester.getRect(pip).top, greaterThan(pipRect.top));
      await tester.pumpAndSettle();
      final closingVideo = await tester.startGesture(tester.getCenter(zone));
      await closingVideo.moveBy(const Offset(0, 30));
      await closingVideo.moveBy(const Offset(0, 90));
      await tester.pump();
      expectFixedNavigation();
      expect(tester.getRect(music), musicRect);
      expect(tester.getRect(pip).top, greaterThan(pipRect.top));
      await closingVideo.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(pip), pipRect);

      final openingMusic = await tester.startGesture(tester.getCenter(music));
      await openingMusic.moveBy(const Offset(0, -30));
      await openingMusic.moveBy(const Offset(0, -50));
      await tester.pump();
      expectFixedNavigation();
      expect(tester.getRect(pip), pipRect);
      expect(tester.getRect(music), musicRect);
      await openingMusic.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('now-playing-sheet')), findsNothing);

      await tester.tapAt(tester.getTopLeft(music) + const Offset(12, 12));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expectFixedNavigation();
      expect(tester.getRect(pip), pipRect);
      expect(tester.getRect(music).top, greaterThan(musicRect.top));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expectFixedNavigation();
      expect(tester.getRect(pip), pipRect);
      expect(tester.getRect(music).top, greaterThan(musicRect.top));
      await tester.pumpAndSettle();
      expect(tester.getRect(music), musicRect);
      expect(tester.element(find.byType(InlineVideoSurface)), same(surface));

      final beforeSwap = tester.getTopLeft(pip).dx;
      final initialMusicLeft = tester.getTopLeft(music).dx;
      await tester.drag(pip, const Offset(-100, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final duringSwap = tester.getTopLeft(pip).dx;
      expect(duringSwap, lessThan(beforeSwap));
      expect(duringSwap, greaterThan(initialMusicLeft));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(pip).dx, lessThan(tester.getTopLeft(music).dx));
      await tester.drag(music, const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(pip).dx,
        greaterThan(tester.getTopLeft(music).dx),
      );

      await tester.drag(music, const Offset(0, -70));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('fullscreen-now-playing-overlay')),
        findsNothing,
      );
      await tester.tapAt(tester.getTopLeft(music) + const Offset(12, 12));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('fullscreen-now-playing-overlay')),
        findsOneWidget,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.drag(music, const Offset(0, 75));
      await tester.pumpAndSettle();
      expect(music, findsNothing);
      expect(pip, findsOneWidget);
      expect(tester.getSize(pip).width, closeTo(168, 0.5));
      await handler.play();
      await tester.pumpAndSettle();
      expect(music, findsOneWidget);

      await tester.tap(pip);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(840, 710);
      await tester.pumpAndSettle();
      expect(pane, findsOneWidget);
      expect(music, findsOneWidget);
      expect(tester.element(find.byType(InlineVideoSurface)), same(surface));
      await tester.tap(find.byKey(const Key('mini-player-open-sheet')));
      await tester.pumpAndSettle();
      expect(pane, findsNothing);
      expect(find.byKey(const Key('now-playing-title')), findsOneWidget);
      expect(pip, findsOneWidget);
      for (final dx in [-180.0, 180.0]) {
        await tester.fling(
          find.byKey(const Key('now-playing-title')),
          Offset(dx, 0),
          900,
        );
        await tester.pumpAndSettle();
        expect(pane, findsNothing);
        expect(find.byKey(const Key('now-playing-title')), findsOneWidget);
      }
      await tester.tap(pip);
      await tester.pumpAndSettle();
      expect(pane, findsOneWidget);
      expect(music, findsOneWidget);

      await tester.tapAt(tester.getRect(zone).centerLeft + const Offset(48, 0));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byTooltip('PiP로 내리기'), findsNothing);
      await tester.tap(music);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('PiP 닫기'));
      await tester.pumpAndSettle();
      expect(pip, findsNothing);
      expect(find.byType(InlineVideoSurface), findsNothing);
      expect(find.byKey(const Key('now-playing-title')), findsOneWidget);
      expect(core.historyRequests, isEmpty);
      expect(core.downloadRequests, isEmpty);
      expect(engine.loadedPaths, hasLength(1));
    },
  );

  testWidgets(
    'Advancing to an undownloaded music queue item starts it after saving',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);

      final adapters = _FakeMediaAdapters();
      final core = _FakeDownloadFlowCore();
      final handler = ReplicaAudioServiceHandler();
      final engine = _FakeAudioEngine();
      final downloadCompleter = Completer<Map<String, dynamic>>();
      core.trackDownloadCompleter = downloadCompleter;

      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: adapters,
          audioEngine: engine,
          audioServiceHandler: handler,
          fileExistsOverride: (path) =>
              path.contains('track-1') ||
              path.contains('track-2') ||
              path.contains('new-track-1'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('First Track'));
      await tester.pumpAndSettle();
      expect(handler.playbackState.value.playing, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('search-input')), 'demo');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('Undownloaded Song'), findsOneWidget);
      await tester.tap(find.byKey(const Key('track-more-new-track-1')));
      await tester.pumpAndSettle();
      expect(find.text('음악 재생'), findsOneWidget);
      expect(find.text('관심 없음'), findsOneWidget);
      expect(find.text('채널 관심 없음'), findsOneWidget);
      expect(find.text('영상 재생'), findsNothing);
      await tester.tap(find.text('다음에 재생'));
      await tester.pumpAndSettle();
      unawaited(handler.skipToNext());
      await tester.pump();

      expect(engine.loadedPaths.single, contains('track-1.m4a'));
      expect(handler.playbackState.value.playing, isFalse);
      expect(
        find.byKey(const Key('track-downloading-new-track-1')),
        findsOneWidget,
      );
      final initialIndicator = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: find.byKey(const Key('track-downloading-new-track-1')),
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(initialIndicator.value, closeTo(0.0, 0.01));

      core.mockTrackProgress = {
        'new-track-1': const UpdateDownloadProgress(
          downloadedBytes: 600,
          totalBytes: 1000,
        ),
      };
      await tester.pump(const Duration(milliseconds: 200));

      final midIndicator = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: find.byKey(const Key('track-downloading-new-track-1')),
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(midIndicator.value, closeTo(0.6, 0.01));

      await tester.tap(find.byTooltip('음악'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('playlist-tile-all-songs')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('all-songs-downloading-header')),
        findsOneWidget,
      );
      expect(find.text('다운로드 중 · 1곡'), findsOneWidget);
      expect(
        find.byKey(const Key('downloading-track-tile-new-track-1')),
        findsOneWidget,
      );
      expect(find.text('New Artist • 60%'), findsOneWidget);

      final downloadingY = tester
          .getTopLeft(
            find.byKey(const Key('downloading-track-tile-new-track-1')),
          )
          .dy;
      final firstTrackY = tester.getTopLeft(find.text('First Track')).dy;
      expect(downloadingY, lessThan(firstTrackY));

      downloadCompleter.complete({
        'downloaded': {
          'video_id': 'new-track-1',
          'title': 'Undownloaded Song',
          'artist': 'New Artist',
          'duration': '3:30',
          'thumbnail': '',
          'file_path': 'C:\\temp\\storage\\new-track-1.m4a',
          'bytes': 1000,
        },
      });
      await tester.pumpAndSettle();

      expect(engine.loadedPaths.last, contains('new-track-1.m4a'));
      expect(handler.playbackState.value.playing, isTrue);
      expect(
        find.byKey(const Key('all-songs-downloading-header')),
        findsNothing,
      );
      expect(find.byKey(const Key('track-tile-new-track-1')), findsOneWidget);
      final editTrackKey = find.byKey(const Key('edit-select-new-track-1'));
      final selectedTrack = find.byKey(const Key('track-tile-new-track-1'));
      final tabDockSize = tester.getSize(
        find.byKey(const Key('bottom-nav-bar')),
      );
      await tester.ensureVisible(selectedTrack);
      await tester.pumpAndSettle();
      await tester.longPress(selectedTrack);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: editTrackKey,
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('playlist-edit-dock')), findsOneWidget);
      expect(find.byKey(const Key('mini-player')), findsNothing);
      expect(find.byKey(const Key('bottom-nav-bar')), findsNothing);
      expect(find.byIcon(Icons.drag_handle_rounded), findsNothing);

      final editDock = find.byKey(const Key('playlist-edit-dock'));
      expect(tester.getSize(editDock), tabDockSize);
      final selectAll = find.byKey(const Key('detail-edit-select-all'));
      final selectAllSize = tester.getSize(selectAll);
      expect(selectAllSize.width, closeTo(52.0, 2.0));
      expect(selectAllSize.height, selectAllSize.width);
      expect(
        find.descendant(of: selectAll, matching: find.text('전체')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: selectAll,
          matching: find.byIcon(Icons.radio_button_unchecked_rounded),
        ),
        findsOneWidget,
      );
      final addAction = find.byKey(const Key('playlist-edit-add-to-playlist'));
      final deleteAction = find.byKey(const Key('playlist-edit-delete'));
      expect(tester.getSize(addAction), tester.getSize(deleteAction));
      expect(find.byTooltip('음악 재생목록에 추가'), findsOneWidget);
      expect(
        tester.getCenter(find.byIcon(Icons.playlist_add_rounded)).dy,
        lessThan(tester.getCenter(find.text('추가')).dy),
      );
      await tester.tap(selectAll);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: selectAll,
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsOneWidget,
      );
      await tester.tap(selectAll);
      await tester.pumpAndSettle();
      expect(tester.widget<InkWell>(addAction).onTap, isNull);
      expect(tester.widget<InkWell>(deleteAction).onTap, isNull);
      await tester.ensureVisible(editTrackKey);
      await tester.pumpAndSettle();
      await tester.tap(editTrackKey);
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제'));
      await tester.pumpAndSettle();
      expect(editTrackKey, findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('track-tile-new-track-1')), findsOneWidget);

      expect(core.downloadRequests.last['format'], 'opus');
    },
  );

  testWidgets(
    'Playlist settings dialog renames the playlist and only downloads with opt-in',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final adapters = _FakePlaylistNetworkAdapters();
      final core = _FakePlaylistDownloadCore();
      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: adapters,
          audioEngine: _FakeAudioEngine(),
          fileExistsOverride: (path) => path.contains('new-track-1'),
        ),
      );
      await tester.pumpAndSettle();
      final remoteTile = find.byKey(
        const Key('playlist-tile-PL_AUTO_DOWNLOAD_TEST'),
      );
      await tester.drag(
        find.byKey(const PageStorageKey('playlists-shelf-list')),
        const Offset(-120, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(remoteTile);
      await tester.pumpAndSettle();
      expect(core.downloadRequests, isEmpty);
      expect(find.byKey(const Key('detail-play-button')), findsOneWidget);

      Future<void> openEditor() async {
        await tester.tap(find.byKey(const Key('detail-more-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('편집'));
        await tester.pumpAndSettle();
      }

      final trackRow = find.byKey(const Key('track-tile-new-track-1'));
      await tester.ensureVisible(trackRow);
      await tester.longPress(trackRow);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail-playlist-title')), findsOneWidget);
      expect(find.byKey(const Key('edit-drag-new-track-1')), findsOneWidget);
      expect(find.byKey(const Key('playlist-auto-download-off')), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      final off = find.byKey(const Key('playlist-auto-download-off'));
      final wifi = find.byKey(const Key('playlist-auto-download-wifiOnly'));
      final always = find.byKey(const Key('playlist-auto-download-always'));
      final save = find.byKey(const Key('playlist-settings-save'));

      void expectSelected(Finder option) {
        final tile = tester.widget<RadioListTile<dynamic>>(option);
        final group = tester.widget<RadioGroup<dynamic>>(
          find.byWidgetPredicate((widget) => widget is RadioGroup<dynamic>),
        );
        expect(group.groupValue, tile.value);
      }

      Future<void> refreshPlaylist() async {
        final refresh = tester.state<RefreshIndicatorState>(
          find.byType(RefreshIndicator).hitTestable().first,
        );
        unawaited(refresh.show());
        await tester.pumpAndSettle();
      }

      await openEditor();
      expect(find.byKey(const Key('playlist-settings-dialog')), findsOneWidget);
      expect(find.byKey(const Key('playlist-edit-dock')), findsNothing);
      expectSelected(off);
      await tester.tap(always);
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(core.downloadRequests, isEmpty);

      await openEditor();
      expectSelected(off);
      await tester.enterText(
        find.byKey(const Key('playlist-settings-name')),
        'Renamed mix',
      );
      await tester.tap(wifi);
      await tester.pumpAndSettle();
      expectSelected(wifi);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(core.renamedTitle, startsWith('Renamed mix.'));
      expect(core.downloadRequests, isEmpty);
      expect(find.byKey(const Key('detail-play-button')), findsOneWidget);

      adapters.onWifi = true;
      await refreshPlaylist();
      expect(core.downloadRequests, hasLength(1));

      adapters.onWifi = false;
      core.includeNewRemoteTrack = true;
      await refreshPlaylist();
      expect(core.downloadRequests, hasLength(1));

      await openEditor();
      expectSelected(wifi);
      await tester.tap(always);
      await tester.pumpAndSettle();
      expectSelected(always);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(core.downloadRequests, hasLength(2));
      expect(
        (core.downloadRequests.last['track'] as Map)['video_id'],
        'new-track-2',
      );
    },
  );

  testWidgets(
    'Settings audio format switches between Opus and M4A and stays intact across Fold 8 states',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const foldStates = <(String, Size)>[
        ('cover-portrait', Size(360, 840)),
        ('cover-landscape', Size(840, 360)),
        ('unfolded-portrait', Size(710, 840)),
        ('unfolded-landscape', Size(840, 710)),
      ];

      final adapters = _FakeMediaAdapters();
      final core = _FakeDownloadFlowCore();
      final engine = _FakeAudioEngine();
      tester.view.physicalSize = foldStates.first.$2;

      await tester.pumpWidget(
        ReplicaMusicApp(
          jsonStore: TestJsonStore(),
          core: core,
          adapters: adapters,
          audioEngine: engine,
          fileExistsOverride: (path) =>
              path.endsWith('.opus') || path.endsWith('.m4a'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dock-my-page-button')));
      await tester.pumpAndSettle();
      if (find
          .byKey(const Key('my-page-settings-button'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.byKey(const Key('my-page-settings-button')));
      }
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings-storage-category')));
      await tester.pumpAndSettle();
      for (final (_, size) in foldStates) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final settingsScrollable = find
            .descendant(
              of: find.byKey(const Key('settings-storage-page')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.byKey(const Key('settings-audio-format-row')),
          140,
          scrollable: settingsScrollable,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('settings-audio-format-row')),
          findsOneWidget,
        );
        expect(find.text('Opus (.opus)'), findsOneWidget);
      }

      tester.view.physicalSize = foldStates[1].$2;
      await tester.pumpAndSettle();
      final landscapeScrollable = find
          .descendant(
            of: find.byKey(const Key('settings-storage-page')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-audio-format-row')),
        140,
        scrollable: landscapeScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-audio-format-row')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('audio-format-picker-dialog')),
        findsOneWidget,
      );

      await tester.tap(find.text('M4A (.m4a)'));
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('audio-format-picker-dialog')), findsNothing);
      expect(find.text('M4A (.m4a)'), findsOneWidget);

      tester.view.physicalSize = foldStates.first.$2;
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.search_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('search-input')), 'demo');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('track-more-new-track-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('다음에 재생'));
      await tester.pumpAndSettle();

      expect(core.downloadRequests.length, 1);
      expect(core.downloadRequests.last['format'], 'm4a');
    },
  );
}

class _FakeVideoFeedCore extends _FakeMediaCore {
  final requests = <(String, String?)>[];
  final channelRequests = <String>[];
  Completer<Map<String, dynamic>>? pendingHomeRefresh;

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    final op = request['op'];
    if (op == 'video_channel') {
      final url = request['url'] as String;
      channelRequests.add(url);
      return {'id': 'UC0001', 'avatar': ''};
    }
    if (op != 'home_feed' && op != 'search') return super.invoke(request);
    final home = op == 'home_feed';
    final cursor = request['continuation'] as String?;
    requests.add((op as String, cursor));
    if (home && request['refresh'] == true && pendingHomeRefresh != null) {
      return pendingHomeRefresh!.future;
    }
    final prefix = home ? 'home' : 'find';
    final title = home ? '홈' : '검색';
    return {
      if (cursor == null) 'continuation': home ? 'home-next' : 'search-next',
      'tracks': [
        for (final index in (cursor == null ? [1, 2, 3, 4, 5, 6] : [6, 7]))
          {
            'video_id': '${prefix}000000$index',
            'title': index == 7 ? '$title 다음 영상' : '$title 영상 $index',
            'artist': '채널',
            'channel_url': '/channel/UC0001',
            'duration': '5:29',
            'line2': index == 1 ? '33만 · 15시간 전' : '12.3K views · 3 days ago',
          },
      ],
    };
  }
}

class _FakeWatchableMusicCore extends _FakeSearchVideoCore {
  int searchRequests = 0;
  Completer<Map<String, dynamic>>? pendingSearch;
  final channelFeedRequests = <String>[];
  final List<Map<String, dynamic>> accountPlaylistRequests = [];
  final List<Map<String, dynamic>> accountPlaylistVideoRequests = [];
  Completer<Map<String, dynamic>>? pendingPlaylists;
  Completer<Map<String, dynamic>>? pendingSubscriptions;
  Completer<Map<String, dynamic>>? pendingPopularMusic;
  final List<Map<String, dynamic>> watchHistoryRequests = [];
  bool failHistory = false;
  Completer<Map<String, dynamic>>? pendingHistory;
  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    if (request['op'] == 'search') {
      searchRequests++;
      if (pendingSearch != null) return pendingSearch!.future;
    }
    if (request['op'] == 'subscriptions') {
      if (pendingSubscriptions != null) return pendingSubscriptions!.future;
      return {
        'channels': [
          {
            'id': 'UCsub1',
            'title': '구독 채널',
            'url': '/channel/UCsub1',
            'avatar': '',
          },
        ],
        'tracks': [
          {
            'video_id': 'sub0000001',
            'title': '기존 구독 영상',
            'artist': '구독 채널',
            'duration': '3:00',
          },
        ],
      };
    }
    if (request['op'] == 'channel_latest_videos') {
      final url = request['url'] as String;
      channelFeedRequests.add(url);
      return {
        'tracks': [
          {'video_id': url, 'title': '영상 $url', 'artist': '채널'},
        ],
      };
    }
    if (request['op'] == 'popular_music' && pendingPopularMusic != null) {
      return pendingPopularMusic!.future;
    }
    if (request['op'] == 'account_playlists') {
      accountPlaylistRequests.add(Map.of(request));
      if (pendingPlaylists != null) return pendingPlaylists!.future;
      final more = request['continuation'] != null;
      return {
        if (!more) 'continuation': 'playlists-next',
        'playlists': [
          if (!more)
            {
              'id': 'PLordinary',
              'title': 'Ordinary YouTube playlist',
              'url': '/playlist?list=PLordinary',
              'subtitle': '비공개',
              'item_count': '12',
            },
          {
            'id': 'PLmusic',
            'title': 'Account Music.rm',
            'url': '/playlist?list=PLmusic',
          },
          if (more)
            {'id': 'LL', 'title': '좋아요 표시한 동영상', 'url': '/playlist?list=LL'},
        ],
      };
    }
    if (request['op'] == 'account_playlist_videos') {
      accountPlaylistVideoRequests.add(Map.of(request));
      return {
        'tracks': [
          {'video_id': 'playlist123', 'title': 'Account playlist video'},
        ],
      };
    }
    if (request['op'] == 'watch_history') {
      watchHistoryRequests.add(Map.of(request));
      if (failHistory) throw StateError('history unavailable');
      if (pendingHistory != null) return pendingHistory!.future;
      final older = request['continuation'] != null;
      return {
        if (!older) 'continuation': 'history-next',
        'tracks': [
          {
            'video_id': older ? 'older123456' : 'watch123456',
            'title': older ? 'Older watched video' : 'Account watched video',
            'artist': 'YouTube channel',
            'duration': '2:00',
            'thumbnail': '',
          },
        ],
      };
    }
    if (request['op'] == 'account_profile') {
      return {
        'profile': {'name': 'geun', 'handle': '@sample-user'},
      };
    }
    if (request['op'] == 'list_downloaded') {
      return {
        'tracks': [
          {
            'video_id': 'video123456',
            'title': 'Music Clip',
            'artist': 'Artist',
            'duration': '3:20',
            'thumbnail': '',
            'file_path': 'C:\\temp\\storage\\clip.m4a',
          },
        ],
      };
    }
    return super.invoke(request);
  }
}

class _FakeSearchVideoCore extends _FakeHistoryCore {
  final List<Map<String, dynamic>> downloadRequests = [];
  final List<String> videoActions = [];

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    if (request['op'] == 'search') {
      return {
        'tracks': [
          {
            'video_id': 'video123456',
            'title': 'Search Video',
            'artist': 'Artist',
          },
          {
            'video_id': 'track-1',
            'title': 'Saved Search Video',
            'artist': 'Artist',
          },
        ],
      };
    }
    switch (request['op']) {
      case 'video_details':
        return {
          'description': 'Sample description #example',
          'channel_url': '/channel/UC123',
          'facts': [
            {'value': '12,345', 'label': 'views'},
            {'value': '2', 'label': 'days ago'},
          ],
          'comments_count': '2',
          'comments_continuation': 'fixture-comments',
          'rate_tokens': {'LIKE': 'fixture-like', 'INDIFFERENT': 'undo'},
        };
      case 'video_channel':
        return {'handle': '@sample', 'id': 'UC123', 'subscribed': false};
      case 'video_comments':
        return {
          'comments': [
            {'text': 'Fixture comment', 'author': 'Viewer'},
          ],
        };
      case 'related_videos':
        return {
          'videos': [
            {'video_id': 'rel12345678', 'title': 'Related Video'},
          ],
        };
      case 'rate_video':
      case 'subscribe_video_channel':
        videoActions.add(request['op'] as String);
        return {};
      case 'download_track':
        downloadRequests.add(request);
    }
    return super.invoke(request);
  }
}

class _FakePopularMusicCore extends _FakeDownloadFlowCore {
  bool failPopular = false;
  final List<Map<String, dynamic>> popularRequests = [];
  final List<Map<String, dynamic>> playlistRequests = [];

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    if (request['op'] == 'popular_music') {
      popularRequests.add(Map.of(request));
      if (failPopular) throw StateError('unavailable');
      return {
        'sections': [
          {
            'title': 'Top playlists',
            'items': [
              {
                'kind': 'playlist',
                'id': 'PLchart',
                'title': 'Chart playlist',
                'url': '/playlist?list=PLchart&start_radio=1',
                'subtitle': 'Top music',
              },
            ],
          },
          {
            'title': 'Top songs',
            'items': [
              {
                'kind': 'video',
                'video_id': 'new-track-1',
                'title': 'Chart new song',
                'artist': 'Chart artist',
              },
              {'kind': 'unknown', 'title': 'Unsupported entry'},
            ],
          },
        ],
      };
    }
    if (request['op'] == 'music_playlist_tracks') {
      playlistRequests.add(Map.of(request));
      final more = request['continuation'] != null;
      return {
        'continuation': 'chart-next',
        'tracks': [
          {
            'video_id': more ? 'chartTrack2' : 'chartTrack1',
            'title': more ? 'Chart second song' : 'Chart cached song',
            'artist': 'Chart artist',
          },
        ],
      };
    }
    return super.invoke(request);
  }
}

class _FakeDownloadFlowCore extends _FakeMediaCore {
  Completer<Map<String, dynamic>>? trackDownloadCompleter;
  final List<Map<String, dynamic>> downloadRequests = [];

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    switch (request['op']) {
      case 'search':
        return {
          'tracks': [
            {
              'video_id': 'new-track-1',
              'title': 'Undownloaded Song',
              'artist': 'New Artist',
              'duration': '3:30',
              'thumbnail': '',
            },
          ],
        };
      case 'download_track':
        downloadRequests.add(Map<String, dynamic>.of(request));
        return trackDownloadCompleter?.future ??
            Future.value({
              'downloaded': {
                'video_id': 'new-track-1',
                'title': 'Undownloaded Song',
                'artist': 'New Artist',
                'duration': '3:30',
                'thumbnail': '',
                'file_path': request['format'] == 'opus'
                    ? 'C:\\temp\\storage\\new-track-1.opus'
                    : 'C:\\temp\\storage\\new-track-1.m4a',
                'extension': request['format'] == 'opus' ? 'opus' : 'm4a',
                'bytes': 1000,
              },
            });
      default:
        return super.invoke(request);
    }
  }
}

class _FakeThreeTrackCore extends _FakeHistoryCore {
  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    if (request['op'] == 'list_downloaded') {
      return {
        'tracks': [
          {
            'video_id': 'track-1',
            'title': 'First Track',
            'artist': 'Artist One',
            'duration': '3:20',
            'thumbnail': '',
            'file_path': 'C:\\temp\\storage\\track-1.m4a',
          },
          {
            'video_id': 'track-2',
            'title': 'Second Track',
            'artist': 'Artist Two',
            'duration': '4:10',
            'thumbnail': '',
            'file_path': 'C:\\temp\\storage\\track-2.m4a',
          },
          {
            'video_id': 'track-3',
            'title': 'Third Track',
            'artist': 'Artist Three',
            'duration': '2:45',
            'thumbnail': '',
            'file_path': 'C:\\temp\\storage\\track-3.m4a',
          },
        ],
      };
    }
    return super.invoke(request);
  }
}

class _FakeLoggedInAdapters extends _FakeMediaAdapters {
  _FakeLoggedInAdapters({super.dataDir});

  @override
  Future<AppEnvironmentInfo> loadEnvironment({
    String fallbackVersion = '0.1.0',
  }) async {
    return AppEnvironmentInfo(
      version: fallbackVersion,
      cacheDir: '',
      storageDir: 'C:\\temp\\storage',
      deviceName: 'MyFold8',
      dataDir: dataDir,
    );
  }

  @override
  Future<Map<String, dynamic>?> readWebSession() async => {
    'cookie': 'SAPISID=test; SID=test',
    'origin': 'https://www.youtube.com',
  };
}

class _FakeHistoryCore extends _FakeMediaCore {
  final List<Map<String, dynamic>> historyRequests = [];
  int playlistTrackFetchCount = 0;

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    switch (request['op']) {
      case 'rename_playlist':
      case 'create_playlist':
      case 'record_history_track':
      case 'trim_history_playlist':
        historyRequests.add(Map<String, dynamic>.of(request));
        return {};
      case 'playlist_tracks':
        playlistTrackFetchCount++;
        return {'tracks': <dynamic>[]};
      case 'list_playlists':
        return {
          'playlists': [
            {
              'id': 'PL_HISTORY_REMOTE',
              'remote_title': 'History.rm',
              'subtitle': 'YouTube 재생목록',
              'thumbnail': '',
              'updated_at': 0,
            },
            {
              'id': 'PL_HISTORY_OTHER',
              'remote_title': 'History.OfficePC.rm',
              'subtitle': 'YouTube 재생목록',
              'thumbnail': '',
              'updated_at': 0,
            },
            {
              'id': 'PL_DRIVE',
              'remote_title': 'Drive.1700000000.rm',
              'subtitle': 'YouTube 재생목록',
              'thumbnail': '',
              'updated_at': 1700000000,
            },
          ],
        };
      default:
        return super.invoke(request);
    }
  }
}

class _FakePlaylistNetworkAdapters extends _FakeLoggedInAdapters {
  bool onWifi = false;

  @override
  Future<bool> isWifiConnected() async => onWifi;
}

class _FakePlaylistDownloadCore extends _FakeDownloadFlowCore {
  bool includeNewRemoteTrack = false;
  String? renamedTitle;
  final List<dynamic> saved = [];
  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    if (request['op'] == 'rename_playlist') {
      renamedTitle = request['new_remote_title'] as String;
      return {'renamed': true};
    }
    if (request['op'] == 'list_playlists') {
      return {
        'playlists': [
          {'id': 'PL_AUTO_DOWNLOAD_TEST', 'remote_title': 'Offline Mix.rm'},
        ],
      };
    }
    if (request['op'] == 'list_downloaded') return {'tracks': saved.toList()};
    if (request['op'] == 'download_track') {
      final data = await super.invoke(request);
      saved.add(data['downloaded']);
      return data;
    }
    if (request['op'] == 'playlist_tracks') {
      final data = await super.invoke({'op': 'search'});
      return {
        'tracks': [
          ...data['tracks'] as List<dynamic>,
          if (includeNewRemoteTrack)
            {'video_id': 'new-track-2', 'title': 'New remote song'},
        ],
      };
    }
    return super.invoke(request);
  }
}

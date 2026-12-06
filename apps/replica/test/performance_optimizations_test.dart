import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/thumbnail_cache.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/playback/download_manager.dart';
import 'package:replica/playback/playback_persistence.dart';
import 'package:replica/playback/replica_audio_handler.dart';
import 'package:replica/ui/channel_page.dart';
import 'package:replica/ui/video_comments_panel.dart';
import 'package:replica/ui/video_feed_card.dart';
import 'package:replica/ui/video_watch_session.dart';

import 'support/test_backend.dart';

TrackItem _track(String id) => TrackItem(
  id: id,
  title: 'Track $id',
  artist: 'Artist $id',
  duration: '3:00',
  coverColor: const Color(0xFF222222),
  thumbnail: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg',
);

void main() {
  test('Unchanged system media metadata keeps its published item', () {
    final handler = ReplicaAudioServiceHandler();
    handler.updateNowPlaying(track: _track('a'), durationMs: 0);
    final initial = handler.mediaItem.value;
    handler.updateNowPlaying(track: _track('a'), durationMs: 0);
    expect(handler.mediaItem.value, same(initial));
    handler.updateNowPlaying(track: _track('a'), durationMs: 1500);
    expect(
      handler.mediaItem.value?.duration,
      const Duration(milliseconds: 1500),
    );
    handler.updateNowPlaying(
      track: _track('a'),
      durationMs: 1500,
      localArtPath: 'cover.jpg',
    );
    expect(handler.mediaItem.value?.artUri, Uri.file('cover.jpg'));
  });

  test('VideoFeedCard caches formatted subtitle parts per minute bucket', () {
    final t1 = DateTime.utc(2026, 12, 6, 9, 30, 5);
    final t2 = DateTime.utc(2026, 12, 6, 9, 30, 55);
    final first = VideoFeedCard.formatSubtitleParts(
      artist: 'Channel A',
      line1: '12만회',
      line2: '2일 전',
      now: t1,
    );
    final second = VideoFeedCard.formatSubtitleParts(
      artist: 'Channel A',
      line1: '12만회',
      line2: '2일 전',
      now: t2,
    );
    expect(identical(first, second), isTrue);
    expect(first.parts, ['Channel A', '▷12만', '2일 전']);
  });

  test('ThumbnailCache prefers provided URL for small covers and highRes for large covers', () {
    const ytUrl = 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg';
    final smallYt = ThumbnailCache.candidateUrls(ytUrl, highRes: false);
    final largeYt = ThumbnailCache.candidateUrls(ytUrl, highRes: true);
    expect(smallYt.first, ytUrl);
    expect(
      largeYt.first,
      'https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg',
    );

    const lhUrl = 'https://lh3.googleusercontent.com/abc=w120-h120-l90-rj';
    final smallLh = ThumbnailCache.candidateUrls(lhUrl, highRes: false);
    final largeLh = ThumbnailCache.candidateUrls(lhUrl, highRes: true);
    expect(smallLh.first, lhUrl);
    expect(
      largeLh.first,
      'https://lh3.googleusercontent.com/abc=w1080-h1080-l90-rj',
    );
  });

  test(
    'ReplicaPlaybackController appendTracksToQueue guards by queueGeneration',
    () async {
      final core = TestBackend((_) async => const {});
      final downloads = DownloadManager(
        core: core,
        getStorageDir: () => '',
        ensureStoragePermission: () async => true,
      );
      final persistence = PlaybackPersistence(getDataDir: () => '');
      final controller = ReplicaPlaybackController(
        downloadManager: downloads,
        persistence: persistence,
        engine: NoopAudioEngineBackend(),
      );
      addTearDown(() async {
        await controller.dispose();
        downloads.dispose();
      });

      final t1 = _track('t1');
      final t2 = _track('t2');
      final t3 = _track('t3');
      await controller.playTrack(t1, queue: [t1]);
      final gen1 = controller.queueGeneration;

      controller.appendTracksToQueue([t1, t2], expectedQueueGeneration: gen1);
      expect(controller.queue.map((t) => t.id), ['t1', 't2']);

      await controller.playTrack(t3, queue: [t3]);
      final gen2 = controller.queueGeneration;
      expect(gen2, isNot(gen1));

      controller.appendTracksToQueue([t2], expectedQueueGeneration: gen1);
      expect(controller.queue.map((t) => t.id), ['t3']);
    },
  );

  testWidgets('VideoCommentsPanel disables overscroll on comments list', (
    tester,
  ) async {
    final core = TestBackend((_) async => const {});
    final session = VideoWatchSession(
      core,
      _track('dQw4w9WgXcQ'),
      onPlaying: () {},
    );
    addTearDown(session.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VideoCommentsPanel(session: session, onClose: () {}),
        ),
      ),
    );
    final listFinder = find.byKey(const Key('video-comments-list'));
    expect(listFinder, findsOneWidget);
    final config = tester.widget<ScrollConfiguration>(
      find
          .ancestor(of: listFinder, matching: find.byType(ScrollConfiguration))
          .first,
    );
    expect(
      config.behavior.buildOverscrollIndicator(
        tester.element(listFinder),
        const SizedBox(),
        ScrollableDetails.vertical(),
      ),
      isA<SizedBox>(),
    );
  });

  testWidgets('ChannelPage subscribe request does not cancel page loading', (
    tester,
  ) async {
    final secondPage = Completer<Map<String, dynamic>>();
    final subscribeDone = Completer<Map<String, dynamic>>();
    var pageCalls = 0;
    final core = TestBackend((req) async {
      final op = req['op'];
      if (op == 'channel_page') {
        pageCalls++;
        if (pageCalls == 1) {
          return {
            'header': {
              'title': 'Test Channel',
              'channel_id': 'UC123',
              'subscribed': false,
            },
            'tabs': [
              {
                'title': '홈',
                'url': '/channel/UC123/featured',
                'selected': true,
              },
              {
                'title': '동영상',
                'url': '/channel/UC123/videos',
                'selected': false,
              },
            ],
            'sections': const [],
          };
        }
        return secondPage.future;
      }
      if (op == 'subscribe_video_channel') {
        return subscribeDone.future;
      }
      return const {};
    });

    await tester.pumpWidget(
      MaterialApp(
        home: ChannelPage(
          core: core,
          url: '/channel/UC123',
          initialTitle: 'Test Channel',
          webSession: const {'cookie': 'ok'},
          bottomPadding: 0,
          onBack: () {},
          onSelectVideo: (_) {},
          onSelectPlaylist: (_) {},
          onSelectChannel: (_, _, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('동영상'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('구독'));
    await tester.pump();

    subscribeDone.complete(const {'ok': true});
    secondPage.complete(const {
      'title': 'Test Channel',
      'channel_id': 'UC123',
      'sections': [
        {
          'title': 'Videos',
          'layout': 'list',
          'items': [
            {
              'kind': 'video',
              'id': 'vid1',
              'title': 'Loaded After Subscribe',
              'artist': 'Test Channel',
            },
          ],
        },
      ],
    });
    await tester.pumpAndSettle();

    expect(find.text('구독중'), findsOneWidget);
    expect(find.text('Loaded After Subscribe'), findsOneWidget);
  });
}

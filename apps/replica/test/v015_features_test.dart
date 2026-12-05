import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/replica_music_core.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/ui/cancelable_refresh_indicator.dart';
import 'package:replica/ui/channel_page.dart';
import 'package:replica/ui/video_feed_card.dart';
import 'package:replica/ui/video_playlist_panel.dart';

class _ChannelTestCore extends ReplicaMusicCoreBridge {
  _ChannelTestCore({this.longList = false});

  final bool longList;
  final List<Map<String, dynamic>> requests = [];
  Completer<Map<String, dynamic>>? pendingPage;

  @override
  String get coreVersion => 'test';
  @override
  bool get isNativeLoaded => false;
  @override
  bool isReplicaPlaylist(String rawTitle) => rawTitle.endsWith('.rm');
  @override
  String? toRemotePlaylistTitle(String displayTitle) => '$displayTitle.rm';
  @override
  String toDisplayPlaylistTitle(String rawTitle) => rawTitle;

  @override
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) async {
    requests.add(request);
    final url = request['url'] as String? ?? '';
    if (request['op'] == 'channel_page') {
      if (pendingPage != null) return pendingPage!.future;
      final isVideos = url.contains('videos');
      final isShorts = url.endsWith('/shorts');
      return {
        'header': {
          'title': '박종윤(축구)',
          'line1': '@PJY_football',
          'line2': '구독자 81.6만명 · 동영상 1.5만개',
          'channel_id': 'UC1234567890',
          'subscribed': true,
        },
        'tabs': [
          {
            'title': '홈',
            'url': '/channel/UC1234567890',
            'home': true,
            'selected': !isVideos && !isShorts,
          },
          {
            'title': '동영상',
            'url': '/channel/UC1234567890/videos',
            'home': false,
            'selected': isVideos,
          },
          {
            'title': 'Shorts',
            'url': '/channel/UC1234567890/shorts',
            'home': false,
            'selected': isShorts,
          },
        ],
        'chips': [
          {'title': '최신순', 'token': 'tok_latest', 'selected': true},
        ],
        'sections': [
          {
            'title': isVideos ? null : '동영상',
            'layout': 'list',
            'items': [
              if (longList)
                for (var index = 0; index < 20; index++)
                  {
                    'kind': 'video',
                    'video_id': 'abc12345678',
                    'title': '영상 $index',
                    'artist': '박종윤(축구)',
                  },
              {
                'kind': 'video',
                'video_id': isShorts ? 'short123456' : 'abc12345678',
                'title': isShorts
                    ? '쇼츠 테스트 제목'
                    : isVideos
                    ? '최신 업로드 영상'
                    : '홈 추천 영상',
                'artist': '박종윤(축구)',
                'duration': isShorts ? '' : '16:10',
                'line1': isShorts ? '조회수 59만회' : null,
                'line2': isShorts ? null : '36만 · 2일 전',
              },
            ],
          },
        ],
      };
    }
    return {};
  }
}

void main() {
  testWidgets(
    'Live VideoFeedCard renders bottom-left live badge, live avatar ring, and channel tap',
    (tester) async {
      var channelTapped = false;
      final avatar = ValueNotifier<String?>(null);
      addTearDown(avatar.dispose);
      const liveTrack = TrackItem(
        id: 'live1234567',
        title: '[LIVE] 테스트 방송',
        artist: '테스트 채널',
        duration: '',
        coverColor: Colors.red,
        isLive: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VideoFeedCard(
              track: liveTrack,
              channelAvatarListenable: avatar,
              line2: '744명 시청 중',
              onTap: () {},
              onChannelTap: () => channelTapped = true,
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('video-live-badge-live1234567')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('video-avatar-live-badge')), findsOneWidget);
      final ring = find.byKey(const Key('video-avatar-live-ring'));
      final photo = find.descendant(of: ring, matching: find.byType(ClipOval));
      expect(tester.getRect(photo), tester.getRect(ring).deflate(2));
      expect(find.text('라이브'), findsNWidgets(2));
      expect(find.byIcon(Icons.sensors_rounded), findsOneWidget);
      final title = tester.widget<Text>(find.text(liveTrack.title));
      avatar.value = 'https://example.org/avatar.jpg';
      await tester.pump();
      expect(tester.widget<Text>(find.text(liveTrack.title)), same(title));
      expect(
        tester.widget<VideoChannelAvatar>(find.byType(VideoChannelAvatar)).url,
        avatar.value,
      );

      await tester.tap(find.byKey(const ValueKey('video-avatar-live1234567')));
      expect(channelTapped, isTrue);

      final thumbRect = tester.getRect(
        find.byKey(const ValueKey('video-thumbnail-live1234567')),
      );
      final badgeRect = tester.getRect(
        find.byKey(const ValueKey('video-live-badge-live1234567')),
      );
      expect(thumbRect.right - badgeRect.right, closeTo(8, 2));
      expect(thumbRect.bottom - badgeRect.bottom, closeTo(8, 2));
    },
  );

  testWidgets('ChannelPage renders header, tabs, and switches tabs', (
    tester,
  ) async {
    final core = _ChannelTestCore();
    await tester.pumpWidget(
      MaterialApp(
        home: ChannelPage(
          core: core,
          url: '/channel/UC1234567890',
          initialTitle: '박종윤(축구)',
          bottomPadding: 24,
          onBack: () {},
          onSelectVideo: (_) {},
          onSelectPlaylist: (_) {},
          onSelectChannel: (_, _, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('@PJY_football'), findsOneWidget);
    expect(find.text('구독자 81.6만명 · 동영상 1.5만개'), findsOneWidget);
    expect(find.text('구독중'), findsOneWidget);
    expect(find.text('홈 추천 영상'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('channel-tab-1')));
    await tester.pumpAndSettle();
    expect(find.text('최신 업로드 영상'), findsOneWidget);
  });

  testWidgets(
    'Channel tabs follow a drag, retain data, and refresh below tabs',
    (tester) async {
      final core = _ChannelTestCore();
      var selectedVideos = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ChannelPage(
            core: core,
            url: '/channel/UC1234567890',
            initialTitle: '박종윤(축구)',
            bottomPadding: 24,
            onBack: () {},
            onSelectVideo: (_) => selectedVideos++,
            onSelectPlaylist: (_) {},
            onSelectChannel: (_, _, _) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final pages = find.byKey(const Key('channel-tab-pages'));
      final gesture = await tester.startGesture(tester.getCenter(pages));
      await gesture.moveBy(const Offset(-180, 0));
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      final pageView = tester.widget<PageView>(pages);
      expect(pageView.controller!.page, greaterThan(0));
      expect(pageView.controller!.page, lessThan(1));
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('channel-tab-1')));
      await tester.pumpAndSettle();
      expect(
        core.requests.where((r) => '${r['url']}'.endsWith('/videos')),
        hasLength(1),
      );
      await tester.tap(find.byKey(const ValueKey('channel-tab-0')));
      await tester.pumpAndSettle();
      expect(
        core.requests.where((r) => r['url'] == '/channel/UC1234567890'),
        hasLength(1),
      );
      await tester.tap(find.byKey(const ValueKey('channel-tab-1')));
      await tester.pumpAndSettle();
      expect(
        core.requests.where((r) => '${r['url']}'.endsWith('/videos')),
        hasLength(1),
      );
      final refresh = find.byKey(
        const ValueKey('channel-refresh-/channel/UC1234567890/videos'),
      );
      expect(
        tester.getTopLeft(refresh).dy,
        greaterThanOrEqualTo(
          tester.getBottomLeft(find.byKey(const ValueKey('channel-tab-1'))).dy,
        ),
      );
      await tester.drag(refresh, const Offset(0, 350));
      await tester.pumpAndSettle();
      expect(
        core.requests.where((r) => '${r['url']}'.endsWith('/videos')),
        hasLength(2),
      );
      await tester.tap(find.byKey(const ValueKey('channel-tab-2')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('channel-short-tile-short123456')),
      );
      expect(selectedVideos, 1);
    },
  );

  testWidgets('Channel tab restores its scroll after visiting another tab', (
    tester,
  ) async {
    final core = _ChannelTestCore(longList: true);
    await tester.pumpWidget(
      MaterialApp(
        home: ChannelPage(
          core: core,
          url: '/channel/UC1234567890',
          initialTitle: '박종윤(축구)',
          bottomPadding: 24,
          onBack: () {},
          onSelectVideo: (_) {},
          onSelectPlaylist: (_) {},
          onSelectChannel: (_, _, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final home = find.byKey(
      const ValueKey('channel-refresh-/channel/UC1234567890'),
    );
    Finder innerScroll() =>
        find.descendant(of: home, matching: find.byType(Scrollable)).first;
    await tester.drag(home, const Offset(0, -600));
    await tester.pumpAndSettle();
    final offset = tester.state<ScrollableState>(innerScroll()).position.pixels;
    expect(offset, greaterThan(0));
    await tester.tap(find.byKey(const ValueKey('channel-tab-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('channel-tab-0')));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(innerScroll()).position.pixels,
      closeTo(offset, 0.1),
    );
    expect(
      core.requests.where((r) => r['url'] == '/channel/UC1234567890'),
      hasLength(1),
    );
  });

  testWidgets(
    'Channel fits cover and inner screens in both themes and orientations',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final core = _ChannelTestCore();
      for (final brightness in Brightness.values) {
        for (final size in [
          const Size(360, 840),
          const Size(840, 360),
          const Size(710, 840),
          const Size(840, 710),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: ChannelPage(
                core: core,
                url: '/channel/UC1234567890',
                initialTitle: '박종윤(축구)',
                bottomPadding: 24,
                onBack: () {},
                onSelectVideo: (_) {},
                onSelectPlaylist: (_) {},
                onSelectChannel: (_, _, _) {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('channel-tab-2')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$brightness $size');
          expect(find.byKey(const Key('channel-shorts-grid')), findsOneWidget);
          expect(
            find.byKey(const ValueKey('channel-short-tile-short123456')),
            findsOneWidget,
          );
          await tester.drag(
            find.byKey(const Key('channel-tab-pages')),
            const Offset(0, -240),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('channel-tab-2')).hitTestable(),
            findsOneWidget,
          );
        }
      }
      expect(
        core.requests.where((r) => '${r['url']}'.endsWith('/shorts')),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'Channel pull-to-refresh keeps content and uses one loading indicator',
    (tester) async {
      final core = _ChannelTestCore();
      await tester.pumpWidget(
        MaterialApp(
          home: ChannelPage(
            core: core,
            url: '/channel/UC1234567890',
            initialTitle: '박종윤(축구)',
            bottomPadding: 24,
            onBack: () {},
            onSelectVideo: (_) {},
            onSelectPlaylist: (_) {},
            onSelectChannel: (_, _, _) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final refreshFinder = find.byKey(
        const ValueKey('channel-refresh-/channel/UC1234567890'),
      );
      expect(find.byType(VideoFeedCard), findsOneWidget);
      core.pendingPage = Completer<Map<String, dynamic>>();
      final refresh = tester.state<RefreshIndicatorState>(refreshFinder).show();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CustomScrollView).first,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      expect(find.byType(VideoFeedCard), findsOneWidget);
      core.pendingPage!.complete({
        'sections': [
          {
            'title': '동영상',
            'items': [
              {
                'video_id': 'fresh_ch_001',
                'title': '새 채널 영상',
                'artist': '박종윤(축구)',
                'duration': '5:00',
              },
            ],
          },
        ],
      });
      await tester.pumpAndSettle();
      await refresh;
      expect(find.text('새 채널 영상'), findsOneWidget);
    },
  );

  testWidgets(
    'Channel Shorts tab renders 3-column vertical grid with view counts and menu',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final core = _ChannelTestCore();
      TrackItem? selectedVideo;
      TrackItem? menuVideo;
      await tester.pumpWidget(
        MaterialApp(
          home: ChannelPage(
            core: core,
            url: '/channel/UC1234567890',
            initialTitle: '박종윤(축구)',
            bottomPadding: 24,
            onBack: () {},
            onSelectVideo: (track) => selectedVideo = track,
            onVideoMenu: (_, track, _) => menuVideo = track,
            onSelectPlaylist: (_) {},
            onSelectChannel: (_, _, _) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('channel-tab-2')));
      await tester.pumpAndSettle();

      final gridFinder = find.byKey(const Key('channel-shorts-grid'));
      expect(gridFinder, findsOneWidget);
      final grid = tester.widget<SliverGrid>(gridFinder);
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 3);
      expect(find.text('조회수 59만회'), findsOneWidget);
      expect(find.text('쇼츠 테스트 제목'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey('channel-short-more-short123456')),
      );
      await tester.pumpAndSettle();
      expect(menuVideo?.id, 'short123456');

      await tester.tap(
        find.byKey(const ValueKey('channel-short-tile-short123456')),
      );
      await tester.pumpAndSettle();
      expect(selectedVideo?.id, 'short123456');
    },
  );

  testWidgets('VideoPlaylistTrackRow formats views with triangle icon prefix', (
    tester,
  ) async {
    const track = TrackItem(
      id: 'pl-vid-1',
      title: '10년의 치킨게임',
      artist: '슈카월드',
      duration: '19:56',
      coverColor: Colors.blueGrey,
      videoLine2: '조회수 44만회 · 7년 전',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VideoPlaylistTrackRow(track: track, onTap: () {}),
        ),
      ),
    );
    expect(find.text('▷44만  7년 전'), findsOneWidget);
    expect(find.textContaining('조회수'), findsNothing);
  });

  testWidgets(
    'VideoAppearance watchedPercents shows red bar on feed and playlist cards',
    (tester) async {
      const track = TrackItem(
        id: 'watched-vid-1',
        title: '이어보기 테스트 영상',
        artist: '테스트 채널',
        duration: '10:00',
        coverColor: Colors.blueGrey,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: VideoAppearance(
            radius: 10,
            watchedPercentsListenable: ValueNotifier(const {
              'watched-vid-1': 65,
            }),
            child: Scaffold(
              body: ListView(
                children: [
                  VideoFeedCard(track: track, onTap: () {}),
                  VideoPlaylistTrackRow(track: track, onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('video-progress-watched-vid-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('playlist-video-progress-watched-vid-1')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'CancelableRefreshIndicator cancels when dragged back up before release',
    (tester) async {
      var refreshCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CancelableRefreshIndicator(
              onRefresh: () async => refreshCount++,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [SizedBox(height: 600, child: Text('목록'))],
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(const Offset(200, 100));
      await gesture.moveBy(const Offset(0, 260));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(refreshCount, 0);

      final normalGesture = await tester.startGesture(const Offset(200, 100));
      await normalGesture.moveBy(const Offset(0, 260));
      await tester.pump();
      await normalGesture.up();
      await tester.pumpAndSettle();
      expect(refreshCount, 1);
    },
  );
}

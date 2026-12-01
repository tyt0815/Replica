import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/replica_music_core.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/ui/channel_page.dart';
import 'package:replica/ui/video_feed_card.dart';

class _ChannelTestCore extends ReplicaMusicCoreBridge {
  final List<Map<String, dynamic>> requests = [];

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
      final isVideos = url.contains('videos');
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
            'selected': !isVideos,
          },
          {
            'title': '동영상',
            'url': '/channel/UC1234567890/videos',
            'home': false,
            'selected': isVideos,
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
              {
                'kind': 'video',
                'video_id': 'abc12345678',
                'title': isVideos ? '최신 업로드 영상' : '홈 추천 영상',
                'artist': '박종윤(축구)',
                'duration': '16:10',
                'line2': '36만 · 2일 전',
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
      expect(find.text('라이브'), findsNWidgets(2));
      expect(find.byIcon(Icons.sensors_rounded), findsOneWidget);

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
}

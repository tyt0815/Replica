import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/ui/video_feed_card.dart';

void main() {
  testWidgets(
    'Live VideoFeedCard renders bottom-left live badge and live avatar ring',
    (tester) async {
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

      final thumbRect = tester.getRect(
        find.byKey(const ValueKey('video-thumbnail-live1234567')),
      );
      final badgeRect = tester.getRect(
        find.byKey(const ValueKey('video-live-badge-live1234567')),
      );
      expect(badgeRect.left - thumbRect.left, closeTo(8, 2));
      expect(thumbRect.bottom - badgeRect.bottom, closeTo(8, 2));
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/models/video_storyboard.dart';
import 'package:replica/ui/video_player_controls.dart';
import 'package:replica/ui/video_watch_session.dart';

import 'support/test_backend.dart';

void main() {
  test('VideoStoryboard parses spec and maps timestamp to sprite frame', () {
    const spec =
        r'https://i.ytimg.com/sb/dQw4w9WgXcQ/storyboard3_L$L/$N.jpg?sqp=abc'
        r'|48#27#100#10#10#0#default#sig0'
        r'|80#45#60#10#10#2000#M$M#sig1'
        r'|160#90#60#5#5#2000#M$M#sig2';
    final storyboard = VideoStoryboard.parse(spec);
    expect(storyboard, isNotNull);
    expect(storyboard!.level.index, 2);
    expect(storyboard.level.width, 160);
    expect(storyboard.level.height, 90);

    final first = storyboard.frameAt(0, durationMs: 120000)!;
    expect(
      first.sheetUrl,
      'https://i.ytimg.com/sb/dQw4w9WgXcQ/storyboard3_L2/M0.jpg?sqp=abc&sigh=sig2',
    );
    expect(first.sourceRect, const Rect.fromLTWH(0, 0, 160, 90));

    final secondSheet = storyboard.frameAt(54000, durationMs: 120000)!;
    expect(
      secondSheet.sheetUrl,
      'https://i.ytimg.com/sb/dQw4w9WgXcQ/storyboard3_L2/M1.jpg?sqp=abc&sigh=sig2',
    );
    expect(secondSheet.sourceRect, const Rect.fromLTWH(320, 0, 160, 90));
  });

  testWidgets('Dragging seekbar updates chapter label before release', (
    tester,
  ) async {
    final core = TestBackend((_) async => const {});
    final session = VideoWatchSession(
      core,
      const TrackItem(
        id: 'dQw4w9WgXcQ',
        title: 'Test',
        artist: 'Tester',
        duration: '3:00',
        coverColor: Color(0xFF222222),
        thumbnail: '',
      ),
      onPlaying: () {},
    );
    addTearDown(session.dispose);
    session.durationMs = 180000;
    session.positionMs = 10000;
    session.seekable = true;
    session.chapters = const [
      (title: 'Intro', startMs: 0),
      (title: 'Middle', startMs: 60000),
      (title: 'Outro', startMs: 120000),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 225,
            child: VideoPlayerViewport(
              session: session,
              surface: const ColoredBox(color: Colors.black),
              onFullscreen: () {},
              onSwipeDown: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Intro'), findsOneWidget);
    final sliderFinder = find.byKey(const Key('video-seek-slider'));
    final sliderBox = tester.getRect(sliderFinder);
    final gesture = await tester.startGesture(
      Offset(sliderBox.left + 20, sliderBox.center.dy),
    );
    await tester.pump();
    await gesture.moveTo(
      Offset(sliderBox.left + sliderBox.width * 0.78, sliderBox.center.dy),
    );
    await tester.pump();

    expect(find.byKey(const Key('video-seek-preview')), findsOneWidget);
    expect(find.text('Outro'), findsAtLeastNWidgets(1));
    await gesture.up();
    await tester.pump();
  });
}

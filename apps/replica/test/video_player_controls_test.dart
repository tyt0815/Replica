import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/replica_music_core.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/ui/video_player_controls.dart';
import 'package:replica/ui/video_watch_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('io.replicamedia.replica/inline-video/71');

  Future<
    ({
      VideoWatchSession session,
      List<MethodCall> calls,
      Map<String, dynamic> state,
    })
  >
  createSession() async {
    final calls = <MethodCall>[];
    final state = <String, dynamic>{
      'playing': true,
      'positionMs': 5000,
      'durationMs': 30000,
      'bufferedPositionMs': 20000,
      'seekable': true,
      'buffering': false,
      'speed': 1.0,
      'quality': 'auto',
      'actualQuality': 'hd1080',
      'qualities': [
        {'id': 'auto', 'label': '자동'},
        {'id': 'hd1080', 'label': '1080p'},
        {'id': 'hd2160', 'label': '2160p'},
        {'id': 'highres', 'label': '8K'},
      ],
      'captionsEnabled': false,
      'captionTracks': [
        {'id': '.ko', 'label': '한국어', 'languageCode': 'ko', 'automatic': false},
        {'id': 'a.en', 'label': '영어', 'languageCode': 'en', 'automatic': true},
      ],
    };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final arguments = call.arguments as Map<dynamic, dynamic>?;
          switch (call.method) {
            case 'setSpeed':
              state['speed'] = arguments!['speed'];
            case 'setQuality':
              state['quality'] = arguments!['quality'];
            case 'setCaption':
              state['captionId'] = arguments!['id'];
              state['captionsEnabled'] = arguments['id'] != null;
            case 'seek':
              state['positionMs'] = arguments!['positionMs'];
          }
          return state;
        });
    final session = VideoWatchSession(
      NativeReplicaMusicCore.openOrFallback(),
      const TrackItem(
        id: 'video123456',
        title: 'Sample',
        artist: 'Channel',
        duration: '0:30',
        coverColor: Colors.red,
      ),
      onPlaying: () {},
    )..bindPlayer(71);
    await Future<void>.delayed(Duration.zero);
    return (session: session, calls: calls, state: state);
  }

  Widget viewport(
    VideoWatchSession session, {
    bool fullscreen = false,
    VoidCallback? onFullscreen,
  }) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 360,
          height: 203,
          child: VideoPlayerViewport(
            session: session,
            surface: const ColoredBox(color: Colors.black),
            fullscreen: fullscreen,
            onFullscreen: onFullscreen ?? () {},
            onSwipeDown: () {},
          ),
        ),
      ),
    ),
  );

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('Seek preview survives native progress until release', (
    tester,
  ) async {
    final fixture = (await tester.runAsync(createSession))!;
    addTearDown(fixture.session.dispose);
    fixture.session.updatePlaybackState({'playing': false});
    await tester.pumpWidget(viewport(fixture.session));
    final finder = find.byKey(const Key('video-seek-slider'));
    final slider = tester.widget<Slider>(finder);
    slider.onChangeStart!(6000);
    slider.onChanged!(12000);
    fixture.session.updatePlaybackState({'positionMs': 7000});
    await tester.pump();
    expect(tester.widget<Slider>(finder).value, 12000);
    expect(find.text('0:12 / 0:30'), findsOneWidget);
    final seeks = fixture.calls.where((call) => call.method == 'seek');
    expect(seeks, isEmpty);
    slider.onChangeEnd!(12000);
    await tester.pump();
    expect(seeks.single.arguments['positionMs'], 12000);
  });

  testWidgets('Caption cues update independently of playback controls', (
    tester,
  ) async {
    final fixture = (await tester.runAsync(createSession))!;
    final session = fixture.session;
    addTearDown(session.dispose);
    session.updatePlaybackState({'playing': false, 'captionsEnabled': true});
    await tester.pumpWidget(viewport(session));
    final button = find.byType(VideoPlaybackButton);
    final original = tester.widget(button);
    for (final cue in ['첫 줄', '다음 줄']) {
      session.updatePlaybackState({
        'captionLines': [
          {'text': cue},
        ],
      });
      await tester.pump();
      expect(find.text(cue), findsOneWidget);
      expect(tester.widget(button), same(original));
    }
    session.updatePlaybackState({'captionLines': <Object>[]});
    await tester.pump();
    expect(find.text('다음 줄'), findsNothing);
  });

  for (final fullscreen in [false, true]) {
    testWidgets(
      'Paused video disables auto-hide but allows tap toggle (fullscreen: $fullscreen)',
      (tester) async {
        final fixture = await tester.runAsync(createSession);
        final session = fixture!.session;
        addTearDown(session.dispose);
        fixture.state['playing'] = false;
        session.updatePlaybackState({'playing': false});
        await tester.pumpWidget(viewport(session, fullscreen: fullscreen));
        await tester.pump(const Duration(seconds: 4));
        expect(find.byTooltip('영상 재생'), findsOneWidget);
        final tapPoint =
            tester
                .getRect(find.byKey(const Key('video-surface-tap')))
                .centerLeft +
            const Offset(48, 0);
        await tester.tapAt(tapPoint);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.byTooltip('영상 재생'), findsNothing);
        await tester.tapAt(tapPoint);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.byTooltip('영상 재생'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        expect(find.byTooltip('영상 재생'), findsOneWidget);
        fixture.state['playing'] = true;
        session.updatePlaybackState({'playing': true});
        await tester.pump();
        expect(find.byTooltip('영상 일시정지'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.byTooltip('영상 일시정지'), findsNothing);
        fixture.state['playing'] = false;
        session.updatePlaybackState({'playing': false});
        await tester.pumpAndSettle();
        expect(find.byTooltip('영상 재생'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'Hidden controls keep seeking available without a visible thumb',
    (tester) async {
      final fixture = await tester.runAsync(createSession);
      final session = fixture!.session;
      addTearDown(session.dispose);
      await tester.pumpWidget(viewport(session));
      final slider = find.byKey(const Key('video-seek-slider'));
      expect(slider, findsOneWidget);
      expect(find.byTooltip('다음 영상'), findsNothing);
      final themeFinder = find
          .ancestor(of: slider, matching: find.byType(SliderTheme))
          .first;
      RoundSliderThumbShape thumb() =>
          tester.widget<SliderTheme>(themeFinder).data.thumbShape!
              as RoundSliderThumbShape;
      expect(thumb().enabledThumbRadius, 0);
      final rect = tester.getRect(slider);
      expect(rect.height, 30);
      final theme = tester.widget<SliderTheme>(themeFinder).data;
      final trackRect = theme.trackShape!.getPreferredRect(
        parentBox: tester.renderObject<RenderBox>(slider),
        sliderTheme: theme,
      );
      expect(trackRect.center.dy, rect.height / 2);
      await tester.tapAt(
        Offset(rect.left + rect.width * .25, rect.center.dy - 14),
      );
      await tester.pump();
      expect(
        fixture.calls
            .lastWhere((call) => call.method == 'seek')
            .arguments['positionMs'],
        closeTo(7500, 1000),
      );
      await tester.tapAt(
        Offset(rect.left + rect.width * .75, rect.center.dy + 14),
      );
      await tester.pump();
      expect(
        fixture.calls
            .lastWhere((call) => call.method == 'seek')
            .arguments['positionMs'],
        closeTo(22500, 1000),
      );
      expect(find.byTooltip('영상 일시정지'), findsNothing);
      await tester.tap(find.byKey(const Key('video-surface-tap')));
      await tester.pump(const Duration(milliseconds: 350));
      expect(thumb().enabledThumbRadius, 7);
      expect(find.byTooltip('영상 일시정지'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Fullscreen hides seekbar when controls are hidden and shows header without minimize button',
    (tester) async {
      final fixture = await tester.runAsync(createSession);
      final session = fixture!.session;
      addTearDown(session.dispose);
      session.chapters = [
        (title: '인트로', startMs: 0),
        (title: '본편', startMs: 15000),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VideoPlayerViewport(
              session: session,
              surface: const ColoredBox(color: Colors.black),
              fullscreen: true,
              onFullscreen: () {},
              onSwipeDown: () {},
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('video-seek-slider')), findsNothing);
      await tester.tap(find.byKey(const Key('video-surface-tap')));
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byKey(const Key('video-seek-slider')), findsOneWidget);
      expect(find.byKey(const Key('video-fullscreen-header')), findsOneWidget);
      expect(find.byKey(const Key('video-minimize')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Cumulative double, triple, and quadruple taps seek 10, 20, 30 seconds',
    (tester) async {
      final fixture = await tester.runAsync(createSession);
      final session = fixture!.session;
      addTearDown(session.dispose);
      await tester.pumpWidget(viewport(session));
      final surface = find.byKey(const Key('video-surface-tap'));
      final rect = tester.getRect(surface);
      final rightTap = Offset(rect.left + rect.width * 0.8, rect.center.dy);
      await tester.tapAt(rightTap);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(rightTap);
      await tester.pump();
      expect(find.text('+10'), findsOneWidget);
      await tester.tapAt(rightTap);
      await tester.pump();
      expect(find.text('+20'), findsOneWidget);
      await tester.tapAt(rightTap);
      await tester.pump();
      expect(find.text('+30'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('+30'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Hold speed restores the selected speed on release, cancellation and removal',
    (tester) async {
      final fixture = await tester.runAsync(createSession);
      final session = fixture!.session;
      addTearDown(session.dispose);
      await session.setSpeed(1.5);
      await tester.pumpWidget(viewport(session));
      final surface = find.byKey(const Key('video-surface-tap'));
      final press = await tester.startGesture(tester.getCenter(surface));
      await tester.pump(const Duration(milliseconds: 600));
      expect(session.speed, 2);
      expect(find.text('2배속'), findsOneWidget);
      await press.up();
      await tester.pump();
      expect(session.speed, 1.5);
      expect(find.text('2배속'), findsNothing);
      expect(
        fixture.calls
            .where((call) => call.method == 'setSpeed')
            .map((call) => (call.arguments as Map)['speed']),
        [1.5, 2.0, 1.5],
      );
      final cancel = await tester.startGesture(tester.getCenter(surface));
      await tester.pump(const Duration(milliseconds: 600));
      await cancel.cancel();
      await tester.pump();
      expect(session.speed, 1.5);
      final remove = await tester.startGesture(tester.getCenter(surface));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await remove.cancel();
      await tester.pump();
      expect(session.speed, 1.5);
      final temporary = fixture.calls
          .where((call) => call.method == 'setSpeed')
          .skip(1);
      expect(
        temporary.every((call) => (call.arguments as Map)['temporary'] == true),
        isTrue,
      );
    },
  );

  testWidgets(
    'Video settings use available qualities, speed and caption languages',
    (tester) async {
      final fixture = await tester.runAsync(createSession);
      final session = fixture!.session;
      addTearDown(session.dispose);
      session.chapters = [
        (title: '인트로', startMs: 0),
        (title: '본편', startMs: 10000),
      ];
      await tester.pumpWidget(viewport(session));
      await tester.tap(find.byKey(const Key('video-surface-tap')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('0:05 / 0:30'), findsOneWidget);
      await tester.tap(find.byKey(const Key('video-autoplay-toggle')));
      expect(session.autoplay, isFalse);
      await tester.tap(find.byKey(const Key('video-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('화질'));
      await tester.pumpAndSettle();
      expect(find.text('2160p'), findsOneWidget);
      expect(find.text('8K'), findsNothing);
      await tester.tap(find.text('2160p'));
      await tester.pumpAndSettle();
      expect(session.quality, 'hd2160');
      await tester.tap(find.byKey(const Key('video-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('재생 속도'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1.5x'));
      await tester.pumpAndSettle();
      expect(session.speed, 1.5);
      await tester.tap(find.byKey(const Key('video-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('자막'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('한국어'));
      await tester.pumpAndSettle();
      expect(session.captionId, '.ko');
      await tester.tap(find.byKey(const Key('video-chapters')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('본편'));
      await tester.pumpAndSettle();
      expect(session.positionMs, 10000);
    },
  );

  testWidgets('Vertical gestures enter and leave fullscreen', (tester) async {
    final fixture = await tester.runAsync(createSession);
    final session = fixture!.session;
    addTearDown(session.dispose);
    var changes = 0;
    await tester.pumpWidget(viewport(session, onFullscreen: () => changes++));
    Future<void> swipe(double direction) async {
      final target = find.byKey(const Key('video-surface-tap'));
      final surface = tester.element(target);
      final gesture = await tester.startGesture(tester.getCenter(target));
      for (var step = 0; step < 6; step++) {
        await gesture.moveBy(Offset(0, direction * 12));
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.element(target), same(surface));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await swipe(-1);
    expect(changes, 1);
    await tester.pumpWidget(
      viewport(session, fullscreen: true, onFullscreen: () => changes++),
    );
    await swipe(1);
    expect(changes, 2);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets(
    'Video controls unify time pill, chapter pill, and fullscreen button height to 28dp',
    (tester) async {
      final fixture = await tester.runAsync(createSession);
      final session = fixture!.session;
      addTearDown(session.dispose);
      session.chapters = const [(title: 'Intro', startMs: 0)];
      session.updatePlaybackState({'playing': false});
      await tester.pumpWidget(viewport(session, fullscreen: true));
      await tester.pump();

      final timeBox = find
          .ancestor(
            of: find.byKey(const Key('video-progress-time')),
            matching: find.byType(Material),
          )
          .first;
      final chapterBox = find.byKey(const Key('video-chapters'));
      final fullscreenButton = find.byKey(const Key('video-fullscreen'));

      expect(tester.getSize(timeBox).height, 28);
      expect(tester.getSize(chapterBox).height, 28);
      expect(tester.getSize(fullscreenButton), const Size(28, 28));
      await tester.pump(const Duration(seconds: 4));
    },
  );
}

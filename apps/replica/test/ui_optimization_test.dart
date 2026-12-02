import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/theme/replica_theme.dart';
import 'package:replica/ui/replica_back_button.dart';
import 'package:replica/ui/replica_button_surface.dart';
import 'package:replica/ui/video_feed_card.dart';
import 'package:replica/ui/video_network_image.dart';

void main() {
  testWidgets(
    'VideoWatchedProgressBar updates only when its own track id changes',
    (tester) async {
      final watched = ValueNotifier<Map<String, int>>({'a': 20, 'b': 10});
      addTearDown(watched.dispose);

      const trackA = TrackItem(
        id: 'a',
        title: 'Track A',
        artist: 'Artist A',
        duration: '3:00',
        coverColor: Colors.blue,
      );
      const trackB = TrackItem(
        id: 'b',
        title: 'Track B',
        artist: 'Artist B',
        duration: '4:00',
        coverColor: Colors.red,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: VideoAppearance(
            radius: 10,
            watchedPercentsListenable: watched,
            child: const Column(
              children: [
                VideoWatchedProgressBar(track: trackA, barKey: Key('bar-a')),
                VideoWatchedProgressBar(track: trackB, barKey: Key('bar-b')),
              ],
            ),
          ),
        ),
      );

      final barA1 = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('bar-a')),
      );
      final barB1 = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('bar-b')),
      );
      expect(barA1.value, closeTo(0.20, 0.001));
      expect(barB1.value, closeTo(0.10, 0.001));

      watched.value = {'a': 55, 'b': 10};
      await tester.pump();

      final barA2 = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('bar-a')),
      );
      final barB2 = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('bar-b')),
      );
      expect(barA2.value, closeTo(0.55, 0.001));
      expect(identical(barB1, barB2), isTrue);
    },
  );

  testWidgets(
    'VideoNetworkImage skips LayoutBuilder when fixed width is given',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 120,
            height: 120,
            child: VideoNetworkImage(
              'https://example.com/thumb.jpg',
              width: 40,
              height: 40,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(VideoNetworkImage),
          matching: find.byType(LayoutBuilder),
        ),
        findsNothing,
      );
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.gaplessPlayback, isTrue);
    },
  );

  testWidgets(
    'ReplicaButtonSurface and ReplicaBackButton use dark surface in dark theme',
    (tester) async {
      final darkTheme = buildReplicaDarkTheme();
      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: Scaffold(
            body: Column(
              children: [
                const ReplicaButtonSurface(
                  key: Key('dark-surface'),
                  child: SizedBox(width: 80, height: 40),
                ),
                ReplicaBackButton(onPressed: () {}),
              ],
            ),
          ),
        ),
      );

      final surfaceMaterial = tester.widget<Material>(
        find.descendant(
          of: find.byKey(const Key('dark-surface')),
          matching: find.byType(Material),
        ),
      );
      expect(surfaceMaterial.color, darkTheme.colorScheme.surfaceContainerHigh);
      expect(surfaceMaterial.color, isNot(Colors.white));

      final backMaterial = tester.widget<Material>(
        find.descendant(
          of: find.byType(ReplicaBackButton),
          matching: find.byType(Material),
        ),
      );
      expect(backMaterial.color, darkTheme.colorScheme.surfaceContainerHigh);
    },
  );
}

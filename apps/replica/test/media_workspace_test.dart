import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/ui/media_workspace.dart';
import 'package:replica/ui/video_network_image.dart';

void main() {
  test(
    'PiP scale uses the gesture origin and respects current pane limits',
    () {
      final size = PipSizeController();
      addTearDown(size.dispose);
      var notifications = 0;
      size.addListener(() => notifications++);
      size.begin(200);
      size.update(1.5, min: 100, max: 350);
      expect(size.width, 300);
      size.update(2, min: 100, max: 350);
      expect(size.width, 350);
      size.update(3, min: 100, max: 350);
      expect(notifications, 2);
      size.end();
      size.update(0.5, min: 100, max: 350);
      expect(size.width, 350);
      size.begin(size.width!);
      size.update(0.5, min: 100, max: 200);
      expect(size.width, 175);
      size.reset();
      expect(size.width, isNull);
    },
  );

  testWidgets('Hidden tabs retain state and refresh data when selected', (
    tester,
  ) async {
    final selected = ValueNotifier(0);
    final revision = ValueNotifier(0);
    addTearDown(selected.dispose);
    addTearDown(revision.dispose);
    final builds = [0, 0];
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: Listenable.merge([selected, revision]),
          builder: (context, _) => RetainedTabView(
            index: selected.value,
            builders: [
              for (var index = 0; index < 2; index++)
                (context) {
                  builds[index]++;
                  return Material(
                    child: Column(
                      children: [
                        Text('tab-$index-${revision.value}'),
                        TextField(key: ValueKey('input-$index')),
                      ],
                    ),
                  );
                },
            ],
          ),
        ),
      ),
    );
    expect(builds, [1, 0]);
    await tester.enterText(find.byType(TextField), 'saved draft');
    selected.value = 1;
    await tester.pump();
    expect(builds, [1, 1]);
    revision.value = 1;
    await tester.pump();
    expect(builds, [1, 2]);
    selected.value = 0;
    await tester.pump();
    expect(find.text('tab-0-1'), findsOneWidget);
    expect(find.text('saved draft'), findsOneWidget);
    expect(builds, [2, 2]);
  });

  for (final presentation in PlaybackPresentation.values) {
    testWidgets('Dock actions survive resizing in ${presentation.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var taps = 0;
      for (final size in [
        const Size(360, 840),
        const Size(840, 360),
        const Size(710, 840),
        const Size(840, 710),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: presentation == PlaybackPresentation.split
                      ? size.width / 2
                      : size.width,
                  child: MediaWorkspaceDock(
                    toast: const Text('toast'),
                    media: TextButton(
                      onPressed: () => taps++,
                      child: const Text('media action'),
                    ),
                    navigation: const Text('navigation'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('media action'));
        expect(find.text('navigation'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      expect(taps, 4);
    });
  }

  testWidgets('Thumbnails decode at a bounded physical display size', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 148,
            height: 84,
            child: VideoNetworkImage('https://example.com/thumbnail.jpg'),
          ),
        ),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as ResizeImage).width, 320);
  });
}

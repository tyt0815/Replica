import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/theme/replica_theme.dart';
import 'package:replica/ui/replica_window.dart';

void main() {
  testWidgets(
    'ReplicaWindow aligns to bottom-center of active split pane without Dialog',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(900, 700);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildReplicaLightTheme(),
          home: Scaffold(
            body: Row(
              children: [
                SizedBox(
                  width: 360,
                  child: ReplicaWindowScope(
                    resolveInsets: (_) => const EdgeInsets.only(right: 540),
                    child: Builder(
                      builder: (ctx) => Center(
                        child: TextButton(
                          key: const Key('open-left-window'),
                          onPressed: () => showReplicaWindow<void>(
                            context: ctx,
                            builder: (_) => const ReplicaActionWindow(
                              key: Key('left-pane-window'),
                              title: Text('왼쪽 창'),
                              content: Text('내용'),
                              actions: [
                                ReplicaWindowAction(
                                  label: '취소',
                                  onPressed: null,
                                ),
                                ReplicaWindowAction(
                                  label: '확인',
                                  onPressed: null,
                                ),
                              ],
                            ),
                          ),
                          child: const Text('Left'),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ReplicaWindowScope(
                    resolveInsets: (_) => const EdgeInsets.only(left: 360),
                    child: Builder(
                      builder: (ctx) => Center(
                        child: TextButton(
                          key: const Key('open-right-window'),
                          onPressed: () => showReplicaWindow<void>(
                            context: ctx,
                            builder: (_) => const ReplicaActionWindow(
                              key: Key('right-pane-window'),
                              title: Text('오른쪽 창'),
                              content: Text('내용'),
                            ),
                          ),
                          child: const Text('Right'),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open-left-window')));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      final leftRect = tester.getRect(
        find.byKey(const Key('left-pane-window')),
      );
      expect(leftRect.center.dx, closeTo(180, 2));
      expect(leftRect.bottom, closeTo(688, 2));
      expect(
        find.byKey(const ValueKey('replica-window-action-divider-1')),
        findsOneWidget,
      );

      await tester.tapAt(const Offset(800, 100));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open-right-window')));
      await tester.pumpAndSettle();

      final rightRect = tester.getRect(
        find.byKey(const Key('right-pane-window')),
      );
      expect(rightRect.center.dx, closeTo(360 + 270, 2));
      expect(rightRect.bottom, closeTo(688, 2));
    },
  );

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets(
      'ReplicaActionWindow renders divider and legible button text in ${mode.name} mode',
      (tester) async {
        final theme = mode == ThemeMode.dark
            ? buildReplicaDarkTheme()
            : buildReplicaLightTheme();
        var confirmed = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: buildReplicaLightTheme(),
            darkTheme: buildReplicaDarkTheme(),
            themeMode: mode,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: TextButton(
                    key: const Key('open-window'),
                    onPressed: () => showReplicaWindow<void>(
                      context: ctx,
                      builder: (wCtx) => ReplicaActionWindow(
                        key: const Key('themed-window'),
                        title: const Text('앱을 업데이트하시겠습니까?'),
                        content: const Text('Replica'),
                        actions: [
                          ReplicaWindowAction(
                            label: '취소',
                            onPressed: () => Navigator.of(wCtx).pop(),
                          ),
                          ReplicaWindowAction(
                            key: const Key('confirm-btn'),
                            label: '업데이트',
                            onPressed: () {
                              confirmed = true;
                              Navigator.of(wCtx).pop();
                            },
                          ),
                        ],
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('open-window')));
        await tester.pumpAndSettle();

        final cardMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byKey(const Key('themed-window')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          cardMaterial.color,
          mode == ThemeMode.dark
              ? theme.colorScheme.surfaceContainerHigh
              : theme.colorScheme.surface,
        );

        final divider = tester.widget<Container>(
          find.byKey(const ValueKey('replica-window-action-divider-1')),
        );
        expect(divider.constraints?.minWidth, 1);
        expect(divider.constraints?.minHeight, 18);

        final confirmText = tester.widget<Text>(find.text('업데이트'));
        expect(confirmText.style?.color, theme.colorScheme.onSurface);

        await tester.tap(find.byKey(const Key('confirm-btn')));
        await tester.pumpAndSettle();
        expect(confirmed, isTrue);
      },
    );
  }
}

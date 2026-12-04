import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/replica_music_core.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/models/video_watch_models.dart';
import 'package:replica/ui/video_comments_panel.dart';
import 'package:replica/ui/video_timestamp_text.dart';
import 'package:replica/ui/video_watch_layout.dart';
import 'package:replica/ui/video_watch_session.dart';

class _PanelCore extends ReplicaMusicCoreBridge {
  final requests = <Map<String, dynamic>>[];
  bool failPost = false;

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
    requests.add(Map.of(request));
    if (request['op'] == 'video_comments') {
      if (request['continuation'] == 'replies-page') {
        return {
          'comments': [
            {
              'id': 'reply-one',
              'text': 'Inline reply at 0:21',
              'author': '@reply',
            },
          ],
        };
      }
      return {
        'comments': [
          {
            'id': 'latest-comment',
            'text': 'Latest comment',
            'author': '@latest',
          },
        ],
      };
    }
    if (request['op'] == 'video_comment_create' ||
        request['op'] == 'video_comment_reply') {
      if (failPost) throw StateError('mock post failed');
      return {
        'comment': {
          'id': 'posted-comment',
          'text': request['text'],
          'author': '@me',
        },
      };
    }
    return {};
  }
}

class _Routes extends NavigatorObserver {
  var pushed = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed++;
    super.didPush(route, previousRoute);
  }
}

VideoWatchSession _session(_PanelCore core, {int comments = 1}) =>
    VideoWatchSession(
        core,
        TrackItem.fromCoreJson({
          'video_id': 'video123456',
          'title': 'Video',
          'artist': 'Channel',
        }),
        onPlaying: () {},
      )
      ..commentsCount = '$comments'
      ..createCommentToken = 'create-token'
      ..commentSort = [
        (title: 'Top comments', token: 'top-sort', selected: true),
        (title: 'Newest first', token: 'new-sort', selected: false),
      ]
      ..comments = [
        const VideoComment(
          id: 'root',
          text: 'Parent timestamp 0:21 and some text',
          author: '@root',
          published: '3개월 전',
          replyCount: '1',
          repliesContinuation: 'replies-page',
          replyToken: 'reply-token',
          likeToken: 'like-token',
        ),
        for (var index = 1; index < comments; index++)
          VideoComment(
            id: 'comment-$index',
            text: 'Comment number $index',
            author: '@author-$index',
          ),
      ];

Future<void> _mount(
  WidgetTester tester,
  VideoWatchSession session, {
  double height = 480,
  double keyboard = 0,
  _Routes? routes,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 640);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      navigatorObservers: [?routes],
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        body: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 640),
            viewInsets: EdgeInsets.only(bottom: keyboard),
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 360,
              height: height,
              child: VideoCommentsPanel(session: session, onClose: () {}),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final panel in VideoWatchPanel.values) {
    testWidgets('$panel header drag preserves the content scroll position', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 840);
      addTearDown(tester.view.reset);
      final session = _session(_PanelCore(), comments: 30)
        ..activePanel = panel
        ..description = List.generate(
          100,
          (index) => 'Description line $index',
        ).join('\n');
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VideoWatchPane(
              session: session,
              surface: const ColoredBox(color: Colors.black),
              playlistQueue: panel == VideoWatchPanel.playlist
                  ? VideoPlaylistQueue(
                      id: 'PLtest',
                      title: '테스트 재생목록',
                      subtitle: '테스트 채널',
                      currentIndex: 0,
                      tracks: [
                        for (var i = 0; i < 20; i++)
                          TrackItem.fromCoreJson({
                            'video_id':
                                'plvideo${i.toString().padLeft(4, '0')}',
                            'title': 'Playlist video $i',
                            'artist': 'Channel',
                            'duration': '3:20',
                          }),
                      ],
                    )
                  : null,
              onMinimize: () {},
              onFullscreen: () {},
              onShare: () {},
              onSave: () {},
              onSelectVideo: (_) {},
              onRate: (_) {},
              onSubscribe: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final panelFinder = find.byKey(
        Key(switch (panel) {
          VideoWatchPanel.comments => 'video-comments-panel',
          VideoWatchPanel.details => 'video-description-panel',
          VideoWatchPanel.playlist => 'video-playlist-panel',
        }),
      );
      final list = switch (panel) {
        VideoWatchPanel.comments => find.byKey(
          const Key('video-comments-list'),
        ),
        VideoWatchPanel.playlist => find.byKey(
          const Key('video-playlist-items'),
        ),
        VideoWatchPanel.details => find.descendant(
          of: panelFinder,
          matching: find.byType(ListView),
        ),
      };
      await tester.drag(list, const Offset(0, -300));
      await tester.pumpAndSettle();
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          )
          .position;
      final offset = scroll.pixels;
      expect(offset, greaterThan(0));
      final top = tester.getTopLeft(panelFinder).dy;
      final header = tester.getTopLeft(panelFinder) + const Offset(80, 25);
      final gesture = await tester.startGesture(header);
      await gesture.moveBy(
        const Offset(0, 30),
        timeStamp: const Duration(milliseconds: 100),
      );
      await gesture.moveBy(
        const Offset(0, 40),
        timeStamp: const Duration(seconds: 1),
      );
      await tester.pump();
      expect(tester.getTopLeft(panelFinder).dy, greaterThan(top));
      expect(scroll.pixels, closeTo(offset, 0.1));
      await gesture.up(timeStamp: const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(panelFinder, findsOneWidget);
      expect(tester.getTopLeft(panelFinder).dy, closeTo(top, 0.1));
      expect(scroll.pixels, closeTo(offset, 0.1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Comment draft and scroll survive panel recreation', (
    tester,
  ) async {
    final core = _PanelCore();
    final session = _session(core, comments: 14);
    addTearDown(session.dispose);
    await _mount(tester, session);
    await tester.enterText(
      find.byKey(const Key('video-comment-composer')),
      'unfinished comment',
    );
    await tester.drag(
      find.byKey(const Key('video-comments-list')),
      const Offset(0, -280),
    );
    await tester.pumpAndSettle();
    final offset = session.commentsScrollOffset;
    expect(offset, greaterThan(0));
    await tester.pumpWidget(const SizedBox.shrink());
    await _mount(tester, session);
    final composer = tester.widget<TextField>(
      find.byKey(const Key('video-comment-composer')),
    );
    expect(composer.controller!.text, 'unfinished comment');
    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(const Key('video-comments-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(scroll.position.pixels, closeTo(offset, .1));
    expect(
      core.requests.where((request) => request['op'] == 'video_comment_create'),
      isEmpty,
    );
  });

  testWidgets(
    'Comment header and composer stay fixed while body scrolls and replies expand inline',
    (tester) async {
      final core = _PanelCore();
      final session = _session(core, comments: 14);
      addTearDown(session.dispose);
      final routes = _Routes();
      await _mount(tester, session, routes: routes);
      final close = find.byKey(const Key('video-comments-close'));
      final sort = find.byKey(const Key('video-comment-sort-1'));
      final composer = find.byKey(const Key('video-comment-composer'));
      final closePosition = tester.getTopLeft(close);
      final sortPosition = tester.getTopLeft(sort);
      final composerPosition = tester.getTopLeft(composer);
      final list = find.byKey(const Key('video-comments-list'));
      await tester.drag(list, const Offset(0, -520));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(close), closePosition);
      expect(tester.getTopLeft(sort), sortPosition);
      expect(tester.getTopLeft(composer), composerPosition);
      final scroll = find.descendant(
        of: list,
        matching: find.byType(Scrollable),
      );
      final expand = find.byKey(const Key('video-comment-replies-root'));
      await tester.scrollUntilVisible(expand, -240, scrollable: scroll.first);
      await tester.pumpAndSettle();
      final pushes = routes.pushed;
      await tester.tap(expand);
      await tester.pumpAndSettle();
      expect(find.textContaining('Inline reply at 0:21'), findsOneWidget);
      expect(find.byType(VideoCommentsPanel), findsOneWidget);
      expect(routes.pushed, pushes);
      expect(
        core.requests.where(
          (request) => request['continuation'] == 'replies-page',
        ),
        hasLength(1),
      );
      await tester.tap(expand);
      await tester.pumpAndSettle();
      expect(find.textContaining('Inline reply at 0:21'), findsNothing);
      await tester.tap(expand);
      await tester.pumpAndSettle();
      expect(find.textContaining('Inline reply at 0:21'), findsOneWidget);
      expect(
        core.requests.where(
          (request) => request['continuation'] == 'replies-page',
        ),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'A timestamp inside a visible comment seeks the bound player without leaving the panel',
    (tester) async {
      const channel = MethodChannel(
        'io.replicamedia.replica/inline-video/1337',
      );
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            if (call.method == 'state') {
              return {'seekable': true, 'durationMs': 100000};
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      final session = _session(_PanelCore());
      addTearDown(session.dispose);
      session.bindPlayer(1337);
      await _mount(tester, session);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(VideoTimestampText).first,
          matching: find.byType(RichText),
        ),
      );
      final offset = session.comments.first.text.indexOf('0:21');
      final box = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: offset, extentOffset: offset + 4),
          )
          .first;
      await tester.tapAt(paragraph.localToGlobal(box.toRect().center));
      await tester.pumpAndSettle();
      expect(calls.where((call) => call.method == 'seek').single.arguments, {
        'positionMs': 21000,
      });
      expect(session.positionMs, 21000);
      expect(find.byType(VideoCommentsPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Failed posting preserves the draft, changing sort keeps it, and retry posts once successfully',
    (tester) async {
      final core = _PanelCore()..failPost = true;
      final session = _session(core);
      addTearDown(session.dispose);
      await _mount(tester, session, height: 300, keyboard: 260);
      final composer = find.byKey(const Key('video-comment-composer'));
      await tester.enterText(composer, 'Keep my draft');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('video-comment-send')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(composer).controller!.text,
        'Keep my draft',
      );
      expect(find.text('댓글을 게시하지 못했습니다. 다시 시도해 주세요.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('video-comment-sort-1')));
      await tester.pumpAndSettle();
      expect(session.selectedCommentSort, 'new-sort');
      expect(
        core.requests.where((request) => request['continuation'] == 'new-sort'),
        hasLength(1),
      );
      expect(
        tester.widget<TextField>(composer).controller!.text,
        'Keep my draft',
      );
      core.failPost = false;
      await tester.tap(find.byKey(const Key('video-comment-send')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(composer).controller!.text, isEmpty);
      expect(session.comments.first.text, 'Keep my draft');
      expect(
        core.requests.where(
          (request) => request['op'] == 'video_comment_create',
        ),
        hasLength(2),
      );
      expect(find.text('댓글을 게시하지 못했습니다. 다시 시도해 주세요.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Read-only comments keep composer and reactions disabled without sending requests',
    (tester) async {
      final core = _PanelCore();
      final session = _session(core)
        ..createCommentToken = null
        ..comments = const [
          VideoComment(
            id: 'readonly',
            text: 'Read only comment',
            author: '@reader',
          ),
        ];
      addTearDown(session.dispose);
      await _mount(tester, session, height: 240);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('video-comment-composer')))
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const Key('video-comment-like-readonly')),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const Key('video-comment-dislike-readonly')),
            )
            .onPressed,
        isNull,
      );
      expect(core.requests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Expanding 44 replies builds only visible reply rows lazily', (
    tester,
  ) async {
    final thread = VideoReplyThread(null)
      ..expanded = true
      ..comments = [
        for (var i = 0; i < 44; i++)
          VideoComment(id: 'reply-$i', text: '답글 본문 $i', author: '@user$i'),
      ];
    final session = _session(_PanelCore())..replies['root'] = thread;
    addTearDown(session.dispose);
    await _mount(tester, session, height: 360);
    expect(find.text('답글 본문 0'), findsOneWidget);
    expect(find.text('답글 본문 43'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

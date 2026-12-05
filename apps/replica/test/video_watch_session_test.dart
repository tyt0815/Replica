import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:replica/core/replica_music_core.dart';
import 'package:replica/models/library_models.dart';
import 'package:replica/models/video_watch_models.dart';
import 'package:replica/playback/replica_audio_handler.dart';
import 'package:replica/ui/video_timestamp_text.dart';
import 'package:replica/ui/video_watch_session.dart';
import 'package:replica/ui/video_player_controls.dart';

class _SessionCore extends ReplicaMusicCoreBridge {
  _SessionCore(this.respond);

  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) respond;
  final requests = <Map<String, dynamic>>[];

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
  Future<Map<String, dynamic>> invoke(Map<String, dynamic> request) {
    requests.add(Map.of(request));
    return respond(request);
  }
}

VideoWatchSession _session(
  _SessionCore core, {
  VoidCallback? onPlaying,
  VoidCallback? onEnded,
}) => VideoWatchSession(
  core,
  TrackItem.fromCoreJson({
    'video_id': 'video123456',
    'title': 'Video',
    'artist': 'Channel',
  }),
  onPlaying: onPlaying ?? () {},
  onEnded: onEnded,
);

Future<void> _flush() => Future<void>.delayed(Duration.zero);

Future<void> _nativeEvent(
  String name,
  String method, [
  Object? arguments,
]) async {
  final complete = Completer<void>();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, arguments),
        ),
        (_) => complete.complete(),
      );
  await complete.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final fullscreen in [false, true]) {
    testWidgets('Progress updates in fullscreen=$fullscreen', (tester) async {
      final session = _session(_SessionCore((_) async => {}));
      addTearDown(session.dispose);
      session.updatePlaybackState({'durationMs': 120000, 'seekable': true});
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 300,
              child: VideoPlayerViewport(
                session: session,
                surface: const ColoredBox(color: Colors.black),
                fullscreen: fullscreen,
                onFullscreen: () {},
                onSwipeDown: () {},
              ),
            ),
          ),
        ),
      );
      var controls = 0;
      session.controlsChanges.addListener(() => controls++);
      session.updatePlaybackState({'positionMs': 15000});
      await tester.pump();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 15000);
      expect(find.text('0:15 / 2:00'), findsOneWidget);
      expect(controls, 0);
    });
  }

  test(
    'Progress deltas preserve settings and only notify progress listeners',
    () {
      final session = _session(_SessionCore((_) async => {}));
      addTearDown(session.dispose);
      session.updatePlaybackState({
        'playing': true,
        'seekable': true,
        'durationMs': 120000,
        'qualities': [
          {'id': 'hd1080', 'label': '1080p'},
        ],
        'captionsEnabled': true,
        'captionTracks': [
          {'id': 'ko', 'label': '한국어'},
        ],
        'captionLines': [
          {'text': '자막'},
        ],
      });
      final qualities = session.qualities;
      final captions = session.captionTracks;
      var progress = 0;
      var controls = 0;
      session.addListener(() => progress++);
      session.controlsChanges.addListener(() => controls++);
      session.updatePlaybackState({'positionMs': 1000});
      session.updatePlaybackState({
        'positionMs': 2000,
        'bufferedPositionMs': 3000,
      });
      expect(progress, 2);
      expect(controls, 0);
      expect(session.playing, isTrue);
      expect(session.captionsEnabled, isTrue);
      expect(session.qualities, same(qualities));
      expect(session.captionTracks, same(captions));
      expect(session.captionLines, ['자막']);
      var textUpdates = 0;
      session.captionText.addListener(() => textUpdates++);
      session.updatePlaybackState({
        'captionLines': [
          {'text': '다음 줄'},
        ],
      });
      session.updatePlaybackState({
        'captionLines': [
          {'text': '다음 줄'},
        ],
      });
      expect(textUpdates, 1);
      expect(controls, 0);
      expect(progress, 2);
      session.updatePlaybackState({'buffering': true});
      expect(controls, 1);
      session.updatePlaybackState({'captionLines': <Object>[]});
      expect(session.captionLines, isEmpty);
      expect(textUpdates, 2);
      expect(controls, 1);
    },
  );

  test(
    'Watch facts put views first and use feed-style relative dates',
    () async {
      final session = _session(
        _SessionCore(
          (_) async => {
            'facts': [
              {'value': '135,663', 'label': '조회수'},
              {'value': '2026년 8월 24일', 'label': '게시일'},
              {'value': '1천', 'label': '좋아요'},
            ],
          },
        ),
      );
      addTearDown(session.dispose);
      await session.loadDetails();
      expect(session.displayMetadata.first, '조회수 13.5만');
      expect(session.displayMetadata[1], matches(RegExp(r'^\d+(개월|년|일) 전$')));
      expect(session.displayMetadata.length, 2);
    },
  );

  test('Watch facts format Korean month-day-year factoids and preserve hourly feed age', () async {
    final now = DateTime.now();
    final twoDaysAgo = now.subtract(const Duration(days: 2));
    final monthDaySession = _session(
      _SessionCore(
        (_) async => {
          'facts': [
            {'value': '12,000', 'label': '조회수'},
            {
              'value': '${twoDaysAgo.month}월 ${twoDaysAgo.day}일',
              'label': '${twoDaysAgo.year}년',
            },
          ],
        },
      ),
    );
    addTearDown(monthDaySession.dispose);
    await monthDaySession.loadDetails();
    expect(monthDaySession.displayMetadata, ['조회수 1.2만', '2일 전']);

    final hourlySession = VideoWatchSession(
      _SessionCore(
        (_) async => {
          'facts': [
            {'value': '5,000', 'label': '조회수'},
            {'value': '${now.month}월 ${now.day}일', 'label': '${now.year}년'},
          ],
        },
      ),
      const TrackItem(
        id: 'vid-hour',
        title: 'Hourly Video',
        artist: 'Channel',
        duration: '1:00',
        coverColor: Colors.red,
        videoLine2: '조회수 5천회 · 1시간 전',
      ),
      onPlaying: () {},
    );
    addTearDown(hourlySession.dispose);
    await hourlySession.loadDetails();
    expect(hourlySession.displayMetadata, ['조회수 5000', '1시간 전']);
  });

  test('Timestamps parse clock bounds and keep long running video clocks', () {
    expect(videoTimestampMs('0:00'), 0);
    expect(videoTimestampMs('13:29'), 809000);
    expect(videoTimestampMs('1:02:03'), 3723000);
    expect(videoTimestampMs('123:45'), 7425000);
    expect(videoTimestampMs('1:60'), isNull);
    expect(videoTimestampMs('1:02:60'), isNull);
    expect(videoTimestampMs('00:00:001'), isNull);
    expect(videoClock(-100), '0:00');
    expect(videoClock(3723000), '1:02:03');
    expect(videoClock(3660000), '1:01:00');
    expect(
      videoTimestampPattern
          .allMatches('0:21 intro, 1:02:03 final, 12:99 invalid')
          .map((match) => match.group(0)),
      ['0:21', '1:02:03'],
    );
  });

  test(
    'Comment sort token replaces the list and ignores older responses',
    () async {
      final oldPage = Completer<Map<String, dynamic>>();
      final core = _SessionCore((request) async {
        if (request['continuation'] == 'old-page') return oldPage.future;
        return {
          'comments': [
            {'id': 'fresh', 'text': 'Latest comment'},
          ],
          'sort': [
            {'title': '최신순', 'token': 'latest-token', 'selected': true},
          ],
          'create_token': 'compose-token',
        };
      });
      final session = _session(core)..commentsContinuation = 'old-page';
      addTearDown(session.dispose);
      final previous = session.loadMoreComments();
      await _flush();
      await session.loadMoreComments(sortToken: 'latest-token');
      oldPage.complete({
        'comments': [
          {'id': 'stale', 'text': 'Previous sort'},
        ],
        'continuation': 'stale-next',
      });
      await previous;
      expect(core.requests.map((request) => request['continuation']), [
        'old-page',
        'latest-token',
      ]);
      expect(session.comments.map((comment) => comment.id), ['fresh']);
      expect(session.selectedCommentSort, 'latest-token');
      expect(session.commentSort.single.selected, isTrue);
      expect(session.createCommentToken, 'compose-token');
      expect(session.commentsContinuation, isNull);
      expect(session.loadingComments, isFalse);
    },
  );

  test('Retry after a failed sort keeps the selected sort token', () async {
    var failures = 1;
    final core = _SessionCore((request) async {
      if (request['continuation'] == 'latest-sort' && failures-- > 0) {
        throw StateError('temporary comment failure');
      }
      return {
        'comments': [
          {'id': 'new', 'text': 'Latest'},
        ],
      };
    });
    final session = _session(core)..commentsContinuation = 'old-sort-page';
    addTearDown(session.dispose);
    await session.loadMoreComments(sortToken: 'latest-sort');
    expect(session.commentsError, isNotNull);
    await session.loadMoreComments();
    expect(core.requests.map((request) => request['continuation']), [
      'latest-sort',
      'latest-sort',
    ]);
    expect(session.comments.single.id, 'new');
    expect(session.commentsError, isNull);
  });

  test(
    'Comment pagination merges stable IDs and stops a repeated next cursor',
    () async {
      final core = _SessionCore(
        (request) async => request['continuation'] == 'first'
            ? {
                'comments': [
                  {'id': 'one', 'text': 'First'},
                ],
                'continuation': 'second',
              }
            : {
                'comments': [
                  {'id': 'one', 'text': 'Updated'},
                  {'id': 'two', 'text': 'Second'},
                ],
                'continuation': 'second',
              },
      );
      final session = _session(core)..commentsContinuation = 'first';
      addTearDown(session.dispose);
      await session.loadMoreComments();
      await session.loadMoreComments();
      await session.loadMoreComments();
      expect(core.requests, hasLength(2));
      expect(session.comments.map((comment) => comment.id), ['one', 'two']);
      expect(session.comments.first.text, 'Updated');
      expect(session.commentsContinuation, isNull);
    },
  );

  test('Replies expand in their parent thread and preserve the loaded cache when folded', () async {
    final response = Completer<Map<String, dynamic>>();
    final core = _SessionCore((_) => response.future);
    final session = _session(core);
    addTearDown(session.dispose);
    const comment = VideoComment(
      id: 'parent',
      text: 'Parent',
      replyCount: '2',
      repliesContinuation: 'reply-token',
    );
    session.comments = [comment];
    session.toggleReplies(comment);
    expect(session.replies['parent']!.expanded, isTrue);
    expect(session.replies['parent']!.loading, isTrue);
    session.toggleReplies(comment);
    expect(session.replies['parent']!.expanded, isFalse);
    response.complete({
      'comments': [
        {'id': 'reply', 'text': 'First copy'},
        {'id': 'reply', 'text': 'Reply'},
      ],
    });
    await _flush();
    session.toggleReplies(comment);
    await _flush();
    final thread = session.replies['parent']!;
    expect(core.requests.single['continuation'], 'reply-token');
    expect(thread.expanded, isTrue);
    expect(thread.comments.single.text, 'Reply');
    expect(session.comments.single.id, 'parent');
    expect(thread.continuation, isNull);
  });

  test(
    'A reply response from the previous sort cannot repopulate cleared threads',
    () async {
      final response = Completer<Map<String, dynamic>>();
      final core = _SessionCore(
        (request) async => request['continuation'] == 'reply-token'
            ? response.future
            : {
                'comments': [
                  {'id': 'new-parent', 'text': 'Latest'},
                ],
              },
      );
      final session = _session(core);
      addTearDown(session.dispose);
      const comment = VideoComment(
        id: 'old-parent',
        text: 'Old',
        repliesContinuation: 'reply-token',
      );
      session.comments = [comment];
      session.toggleReplies(comment);
      await session.loadMoreComments(sortToken: 'latest-sort');
      response.complete({
        'comments': [
          {'id': 'old-reply', 'text': 'Old reply'},
        ],
      });
      await _flush();
      expect(session.replies, isEmpty);
      expect(session.comments.single.id, 'new-parent');
    },
  );

  test(
    'Reply pagination stops when the server cycles continuation tokens',
    () async {
      final core = _SessionCore(
        (request) async => {
          'comments': [
            {'id': 'reply', 'text': 'Reply'},
          ],
          'continuation': request['continuation'] == 'first'
              ? 'second'
              : 'first',
        },
      );
      final session = _session(core);
      addTearDown(session.dispose);
      const comment = VideoComment(
        id: 'parent',
        text: 'Parent',
        repliesContinuation: 'first',
      );
      for (var attempt = 0; attempt < 4; attempt++) {
        await session.loadReplies(comment);
      }
      expect(core.requests.length, lessThanOrEqualTo(3));
      expect(session.replies['parent']!.comments, hasLength(1));
      expect(session.replies['parent']!.continuation, isNull);
    },
  );

  test(
    'Comment creation, replies and reactions only send offered action tokens',
    () async {
      final core = _SessionCore(
        (request) async => {
          if (request['op'] != 'video_comment_action')
            'comment': {
              'id': request['op'] == 'video_comment_create'
                  ? 'created'
                  : 'reply',
              'text': request['text'],
            },
        },
      );
      final session = _session(core);
      addTearDown(session.dispose);
      await session.sendComment('No action token');
      expect(core.requests, isEmpty);
      session.createCommentToken = 'create-token';
      await session.sendComment('  New comment  ');
      expect(core.requests.last, {
        'op': 'video_comment_create',
        'token': 'create-token',
        'text': 'New comment',
      });
      expect(session.comments.single.id, 'created');
      const parent = VideoComment(
        id: 'parent',
        text: 'Parent',
        replyToken: 'reply-action',
        likeToken: 'like-action',
        unlikeToken: 'unlike-action',
      );
      session.comments = [parent];
      await session.sendComment('Reply text', replyTo: parent);
      expect(core.requests.last['op'], 'video_comment_reply');
      expect(core.requests.last['token'], 'reply-action');
      expect(session.replies['parent']!.expanded, isTrue);
      expect(session.replies['parent']!.comments.single.id, 'reply');
      await session.rateComment(parent, true);
      expect(core.requests.last['token'], 'like-action');
      expect(session.comments.single.liked, isTrue);
      await session.rateComment(session.comments.single, true);
      expect(core.requests.last['token'], 'unlike-action');
      expect(session.comments.single.liked, isFalse);
    },
  );

  test('Player state provides available 4K and captions and delivers pending seeks when ready', () async {
    const channelName = 'io.replicamedia.replica/inline-video/918';
    const channel = MethodChannel(channelName);
    final commands = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          commands.add(call);
          return call.method == 'state' ? {'seekable': false} : null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final core = _SessionCore((_) async => {});
    var started = 0;
    final session = _session(core, onPlaying: () => started++);
    addTearDown(session.dispose);
    await session.seekTo(25000);
    session.bindPlayer(918);
    await _flush();
    expect(commands.where((call) => call.method == 'seek'), isEmpty);
    await _nativeEvent(channelName, 'state', {
      'playing': true,
      'seekable': true,
      'durationMs': 10000,
      'positionMs': 500,
      'bufferedPositionMs': 5000,
      'speed': 1.5,
      'quality': '2160p',
      'actualQuality': '2160p60',
      'qualities': [
        {'id': '2160p', 'label': '2160p60'},
        {'id': '1080p', 'label': '1080p60'},
      ],
      'captionsEnabled': true,
      'captionId': 'ko',
      'captionTracks': [
        {'id': 'ko', 'label': '한국어', 'languageCode': 'ko', 'automatic': true},
      ],
      'captionLines': [
        {'text': '현재 자막'},
      ],
    });
    await _flush();
    expect(started, 1);
    expect(commands.where((call) => call.method == 'seek').single.arguments, {
      'positionMs': 10000,
    });
    expect(session.positionMs, 10000);
    expect(session.qualities.first.label, '2160p60');
    expect(session.captionTracks.single.languageCode, 'ko');
    expect(session.captionLines, ['현재 자막']);
    await session.setQuality('1080p');
    await session.setSpeed(0.75);
    await session.selectCaption('ko');
    await session.toggleCaptions();
    expect(
      commands.where((call) => call.method == 'setQuality').single.arguments,
      {'quality': '1080p'},
    );
    expect(
      commands.where((call) => call.method == 'setSpeed').single.arguments,
      {'speed': 0.75},
    );
    expect(
      commands.where((call) => call.method == 'setCaption').single.arguments,
      {'id': 'ko'},
    );
    expect(
      commands
          .where((call) => call.method == 'setCaptionsEnabled')
          .single
          .arguments,
      {'enabled': false},
    );
  });

  test('Autoplay toggle controls whether native completion advances to the next video', () async {
    const channelName = 'io.replicamedia.replica/inline-video/919';
    const channel = MethodChannel(channelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => <String, dynamic>{});
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    var advances = 0;
    final session = _session(
      _SessionCore((_) async => {}),
      onEnded: () => advances++,
    );
    addTearDown(session.dispose);
    session.bindPlayer(919);
    await _flush();
    session.toggleAutoplay();
    await _nativeEvent(channelName, 'ended');
    expect(advances, 0);
    session.toggleAutoplay();
    await _nativeEvent(channelName, 'state', {'ended': false, 'playing': true});
    await _nativeEvent(channelName, 'ended');
    expect(advances, 1);
    await _nativeEvent(channelName, 'ended');
    expect(advances, 1);
  });

  testWidgets(
    'Description and comment timestamp links seek to their exact positions',
    (tester) async {
      final seeks = <int>[];
      const text = '[타임라인]\n0:00 인트로\n0:21 쉔 vs 피오라\n1:02:03 마지막 #롤';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 340,
              child: VideoTimestampText(text: text, onSeek: seeks.add),
            ),
          ),
        ),
      );
      await tester.pump();
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      for (final timestamp in ['0:21', '1:02:03']) {
        final offset = text.indexOf(timestamp);
        final boxes = editable.renderEditable.getBoxesForSelection(
          TextSelection(
            baseOffset: offset,
            extentOffset: offset + timestamp.length,
          ),
        );
        await tester.tapAt(
          editable.renderEditable.localToGlobal(boxes.first.toRect().center),
        );
        await tester.pump();
      }
      expect(seeks, [21000, 3723000]);
      expect(tester.takeException(), isNull);
    },
  );

  test('ReplicaAudioServiceHandler routes controls to external video session until detached', () async {
    final handler = ReplicaAudioServiceHandler();
    final events = <String>[];
    handler.onPlay = () async => events.add('music:play');
    handler.onPause = () async => events.add('music:pause');
    handler.onSeek = (pos) async => events.add('music:seek:${pos.inSeconds}');

    handler.attachExternalSession(
      onPlay: () async => events.add('video:play'),
      onPause: () async => events.add('video:pause'),
      onStop: () async => events.add('video:stop'),
      onSeek: (pos) async => events.add('video:seek:${pos.inSeconds}'),
      onSkipNext: () async => events.add('video:next'),
      onSkipPrevious: () async => events.add('video:prev'),
    );
    expect(handler.hasExternalSession, isTrue);

    await handler.play();
    await handler.pause();
    await handler.seek(const Duration(seconds: 42));
    await handler.skipToNext();
    await handler.skipToPrevious();
    expect(events, [
      'video:play',
      'video:pause',
      'video:seek:42',
      'video:next',
      'video:prev',
    ]);

    events.clear();
    handler.detachExternalSession();
    expect(handler.hasExternalSession, isFalse);

    await handler.play();
    await handler.pause();
    await handler.seek(const Duration(seconds: 10));
    expect(events, ['music:play', 'music:pause', 'music:seek:10']);
  });

  test(
    'alwaysNotifyEnded notifies completion even when autoplay is disabled',
    () async {
      const channelName = 'io.replicamedia.replica/inline-video/920';
      const channel = MethodChannel(channelName);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => <String, dynamic>{});
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      var advances = 0;
      final session = VideoWatchSession(
        _SessionCore((_) async => {}),
        TrackItem.fromCoreJson({
          'video_id': 'video123456',
          'title': 'Video',
          'artist': 'Channel',
        }),
        onPlaying: () {},
        onEnded: () => advances++,
        autoplay: false,
        alwaysNotifyEnded: true,
      );
      addTearDown(session.dispose);
      session.bindPlayer(920);
      await _flush();
      await _nativeEvent(channelName, 'ended');
      expect(advances, 1);
    },
  );

  testWidgets(
    'Non-selectable comment timestamp text avoids EditableText and still seeks',
    (tester) async {
      final seeks = <int>[];
      const text = '0:21 하이라이트 구간';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 340,
              child: VideoTimestampText(
                text: text,
                selectable: false,
                onSeek: seeks.add,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(EditableText), findsNothing);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText),
      );
      final box = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 4),
          )
          .first;
      await tester.tapAt(paragraph.localToGlobal(box.toRect().center));
      await tester.pump();
      expect(seeks, [21000]);
    },
  );

  test('ensureRelatedAvatar updates only its channel listenable without notifying contentChanges', () async {
    final core = _SessionCore((request) async {
      if (request['op'] == 'video_channel') {
        return {'avatar': 'https://example.com/avatar.jpg'};
      }
      return {};
    });
    final session = _session(core);
    addTearDown(session.dispose);
    var contentNotifies = 0;
    session.contentChanges.addListener(() => contentNotifies++);
    final avatarListenable = session.relatedAvatarListenable('/channel/UC1');
    final avatarValues = <String?>[];
    avatarListenable.addListener(
      () => avatarValues.add(avatarListenable.value),
    );

    session.ensureRelatedAvatar('/channel/UC1');
    await _flush();

    expect(contentNotifies, 0);
    expect(avatarValues, ['https://example.com/avatar.jpg']);
    expect(
      session.relatedAvatars['/channel/UC1'],
      'https://example.com/avatar.jpg',
    );
  });
}

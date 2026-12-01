import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/replica_music_core.dart';
import '../models/library_models.dart';
import '../models/video_metadata.dart';
import 'player_circle_button.dart';

typedef VideoComment = ({String text, String? author, String? avatar});
typedef RelatedVideo = ({TrackItem track, String? line1, String? line2});

class VideoAppearance extends InheritedWidget {
  const VideoAppearance({
    super.key,
    required this.radius,
    required super.child,
  });
  final double radius;
  static double radiusOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VideoAppearance>()?.radius ??
      10;
  @override
  bool updateShouldNotify(VideoAppearance oldWidget) =>
      radius != oldWidget.radius;
}

class VideoWatchSession extends ChangeNotifier {
  VideoWatchSession(this.core, this.track, {required this.onPlaying});

  final ReplicaMusicCoreBridge core;
  final TrackItem track;
  final VoidCallback onPlaying;
  MethodChannel? _player;
  bool _disposed = false;
  bool playing = false;
  String? title;
  String? channelTitle;
  String? channelHandle;
  String? channelId;
  bool? subscribed;
  String? avatar;
  String? description;
  String? commentsCount;
  String? commentsContinuation;
  String? likeCount;
  String? likeCountLiked;
  String rating = 'INDIFFERENT';
  Map<String, String> _rateTokens = const {};
  List<String> facts = const [];
  List<VideoComment> comments = const [];
  List<RelatedVideo> related = const [];
  final Map<String, String> relatedAvatars = {};
  final Set<String> _pendingRelatedAvatars = {};
  bool loadingComments = false;
  bool updatingSubscription = false;
  bool updatingRating = false;

  String get displayTitle => title ?? track.title;
  String get displayChannel => channelHandle ?? channelTitle ?? track.artist;
  String? get displayedLikes =>
      rating == 'LIKE' ? likeCountLiked ?? likeCount : likeCount;
  String get url => 'https://www.youtube.com/watch?v=${track.id}';

  List<String> get tags =>
      RegExp(r'(?:^|\s)(#[^\s#]+)')
          .allMatches(description ?? '')
          .map((match) => match.group(1)!)
          .toSet()
          .take(2)
          .toList(growable: false);

  void load() {
    unawaited(_loadDetails());
    unawaited(_loadRelated());
  }

  Future<void> _loadDetails() async {
    try {
      final data = await core.invoke({
        'op': 'video_details',
        'video_id': track.id,
      });
      if (_disposed) return;
      title = data['title'] as String?;
      channelTitle = data['channel_title'] as String?;
      avatar = data['avatar'] as String?;
      description = data['description'] as String?;
      commentsCount = data['comments_count'] as String?;
      commentsContinuation = data['comments_continuation'] as String?;
      likeCount = data['like_count'] as String?;
      likeCountLiked = data['like_count_liked'] as String?;
      rating = data['like_status'] as String? ?? 'INDIFFERENT';
      _rateTokens =
          (data['rate_tokens'] as Map?)?.cast<String, String>() ?? const {};
      final now = DateTime.now();
      facts = _rows(data['facts'])
          .map((fact) {
            final value = (fact['value'] as String? ?? '').trim();
            final label = (fact['label'] as String? ?? '').trim();
            final combined = [
              value,
              label,
            ].where((text) => text.isNotEmpty).join(' ');
            final formatted = formatVideoMetadata(combined, now: now);
            if (formatted != combined) return formatted;
            final labeledAge = formatVideoMetadata(label, now: now);
            if (labeledAge.endsWith(' 전')) return labeledAge;
            final formattedValue = formatVideoMetadata(value, now: now);
            return formattedValue == value ? combined : formattedValue;
          })
          .where((text) => text.isNotEmpty)
          .toList(growable: false);
      notifyListeners();
      if (data['channel_url'] case final String url) {
        unawaited(_loadChannel(url));
      }
      if (commentsContinuation != null) unawaited(loadMoreComments());
    } catch (_) {}
  }

  Future<void> _loadChannel(String url) async {
    try {
      final data = await core.invoke({'op': 'video_channel', 'url': url});
      if (_disposed) return;
      channelHandle = data['handle'] as String?;
      channelId = data['id'] as String?;
      subscribed = data['subscribed'] as bool?;
      avatar ??= data['avatar'] as String?;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _loadRelated() async {
    try {
      final data = await core.invoke({
        'op': 'related_videos',
        'video_id': track.id,
      });
      if (_disposed) return;
      related = _rows(data['videos'])
          .map(
            (item) => (
              track: TrackItem.fromCoreJson(item),
              line1: item['line1'] as String?,
              line2: item['line2'] as String?,
            ),
          )
          .where((item) => item.track.id.isNotEmpty)
          .toList(growable: false);
      notifyListeners();
    } catch (_) {}
  }

  void ensureRelatedAvatar(String? url) {
    final target = url?.trim();
    if (target == null ||
        target.isEmpty ||
        relatedAvatars.containsKey(target) ||
        !_pendingRelatedAvatars.add(target)) {
      return;
    }
    unawaited(() async {
      try {
        final data = await core.invoke({'op': 'video_channel', 'url': target});
        final resolved = (data['avatar'] as String?)?.trim() ?? '';
        if (_disposed) return;
        relatedAvatars[target] = resolved;
        if (resolved.isNotEmpty) notifyListeners();
      } catch (_) {
      } finally {
        _pendingRelatedAvatars.remove(target);
      }
    }());
  }

  Future<void> loadMoreComments() async {
    final cursor = commentsContinuation;
    if (cursor == null || loadingComments || _disposed) return;
    loadingComments = true;
    notifyListeners();
    try {
      final data = await core.invoke({
        'op': 'video_comments',
        'continuation': cursor,
      });
      if (_disposed) return;
      commentsCount ??= data['count'] as String?;
      commentsContinuation = data['continuation'] == cursor
          ? null
          : data['continuation'] as String?;
      comments = [
        ...comments,
        for (final item in _rows(data['comments']))
          if (item['text'] case final String text)
            (
              text: text,
              author: item['author'] as String?,
              avatar: item['avatar'] as String?,
            ),
      ];
    } catch (_) {
      commentsContinuation = cursor;
    } finally {
      loadingComments = false;
      if (!_disposed) notifyListeners();
    }
  }

  bool canRate(String value) =>
      _rateTokens.containsKey(rating == value ? 'INDIFFERENT' : value);

  Future<void> rate(String value) async {
    final target = rating == value ? 'INDIFFERENT' : value;
    final token = _rateTokens[target];
    if (token == null || updatingRating || _disposed) return;
    updatingRating = true;
    notifyListeners();
    try {
      await core.invoke({
        'op': 'rate_video',
        'video_id': track.id,
        'status': target,
        'token': token,
      });
      if (!_disposed) rating = target;
    } finally {
      updatingRating = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> toggleSubscription() async {
    final id = channelId;
    final current = subscribed;
    if (id == null || current == null || updatingSubscription || _disposed) {
      return;
    }
    updatingSubscription = true;
    notifyListeners();
    try {
      await core.invoke({
        'op': 'subscribe_video_channel',
        'channel_id': id,
        'subscribed': !current,
      });
      if (!_disposed) subscribed = !current;
    } finally {
      updatingSubscription = false;
      if (!_disposed) notifyListeners();
    }
  }

  Iterable<Map<String, dynamic>> _rows(Object? items) =>
      items is List ? items.whereType<Map<String, dynamic>>() : const [];

  void bindPlayer(int id) {
    if (_disposed) return;
    _player?.setMethodCallHandler(null);
    _player = MethodChannel('io.replicamedia.replica/inline-video/$id');
    _player!.setMethodCallHandler((call) async {
      if (call.method != 'playback' || _disposed) return;
      final next = call.arguments == true;
      if (playing == next) return;
      playing = next;
      if (playing) onPlaying();
      notifyListeners();
    });
  }

  Future<void> pause() => _setPlayback(false);

  Future<void> togglePlayback() => _setPlayback(!playing);

  Future<void> _setPlayback(bool enabled) async {
    try {
      await _player?.invokeMethod<void>(enabled ? 'play' : 'pause');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _player?.setMethodCallHandler(null);
    super.dispose();
  }
}

class InlineVideoSurface extends StatelessWidget {
  const InlineVideoSurface({super.key, required this.session});

  final VideoWatchSession session;

  @override
  Widget build(BuildContext context) => Platform.isAndroid
      ? AndroidView(
          key: ValueKey(session),
          viewType: 'io.replicamedia.replica/inline-video',
          creationParams: {'video_id': session.track.id},
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: session.bindPlayer,
        )
      : const ColoredBox(color: Colors.black);
}

class VideoWatchPane extends StatelessWidget {
  const VideoWatchPane({
    super.key,
    required this.session,
    required this.surface,
    required this.onMinimize,
    required this.onFullscreen,
    required this.onShare,
    required this.onMenu,
    required this.onDetails,
    required this.onComments,
    required this.onSelectVideo,
    required this.onRate,
    required this.onSubscribe,
    this.allowSwipeDown = true,
  });

  final VideoWatchSession session;
  final Widget surface;
  final VoidCallback onMinimize;
  final VoidCallback onFullscreen;
  final VoidCallback onShare;
  final VoidCallback onMenu;
  final VoidCallback onDetails;
  final VoidCallback onComments;
  final ValueChanged<TrackItem> onSelectVideo;
  final ValueChanged<String> onRate;
  final VoidCallback onSubscribe;
  final bool allowSwipeDown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final playerWidth = constraints.maxWidth.clamp(
              0.0,
              constraints.maxHeight * 0.72 * 16 / 9,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ColoredBox(
                  color: Colors.black,
                  child: Center(
                    child: SizedBox(
                      width: playerWidth,
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: VideoPlayerViewport(
                          session: session,
                          surface: surface,
                          onFullscreen: onFullscreen,
                          onSwipeDown: allowSwipeDown ? onMinimize : () {},
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: session,
                    builder: (context, _) => ListView(
                      key: PageStorageKey(session.track.id),
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewPaddingOf(context).bottom + 16,
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      session.displayTitle,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700,
                                            height: 1.25,
                                            letterSpacing: -0.35,
                                          ),
                                    ),
                                  ),
                                  PlayerCircleButton(
                                    tooltip: '영상 작게 보기',
                                    onTap: onMinimize,
                                    icon: Icons.keyboard_arrow_down_rounded,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      [
                                            if (session.facts.isEmpty &&
                                                session.displayedLikes != null)
                                              '좋아요 ${session.displayedLikes}',
                                            ...session.facts,
                                            ...session.tags,
                                          ]
                                          .where((text) => text.isNotEmpty)
                                          .join(' · '),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontSize: 13,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                  if (session.description != null ||
                                      session.facts.isNotEmpty)
                                    TextButton(
                                      onPressed: onDetails,
                                      child: const Text('더보기'),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  _Avatar(url: session.avatar, size: 36),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      session.displayChannel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  if (session.channelId != null) ...[
                                    const SizedBox(width: 12),
                                    FilledButton.tonal(
                                      style: FilledButton.styleFrom(
                                        shape: const StadiumBorder(),
                                      ),
                                      onPressed:
                                          session.updatingSubscription ||
                                              session.subscribed == null
                                          ? null
                                          : onSubscribe,
                                      child: Text(
                                        session.subscribed == true
                                            ? '구독 중'
                                            : '구독',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 18),
                              Wrap(
                                spacing: 16,
                                runSpacing: 12,
                                children: [
                                  _VideoAction(
                                    label: '좋아요',
                                    icon: session.rating == 'LIKE'
                                        ? Icons.thumb_up_rounded
                                        : Icons.thumb_up_outlined,
                                    selected: session.rating == 'LIKE',
                                    onTap:
                                        session.updatingRating ||
                                            !session.canRate('LIKE')
                                        ? null
                                        : () => onRate('LIKE'),
                                  ),
                                  _VideoAction(
                                    label: '싫어요',
                                    icon: session.rating == 'DISLIKE'
                                        ? Icons.thumb_down_rounded
                                        : Icons.thumb_down_outlined,
                                    selected: session.rating == 'DISLIKE',
                                    onTap:
                                        session.updatingRating ||
                                            !session.canRate('DISLIKE')
                                        ? null
                                        : () => onRate('DISLIKE'),
                                  ),
                                  _VideoAction(
                                    label: '공유',
                                    icon: Icons.ios_share_rounded,
                                    onTap: onShare,
                                  ),
                                  IconButton(
                                    tooltip: '영상 메뉴',
                                    icon: const Icon(Icons.more_vert_rounded),
                                    onPressed: onMenu,
                                  ),
                                ],
                              ),
                              if (session.commentsCount != null ||
                                  session.commentsContinuation != null ||
                                  session.comments.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Material(
                                  color: theme.colorScheme.surfaceContainer,
                                  borderRadius: BorderRadius.circular(20),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: onComments,
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            [
                                              '댓글',
                                              ?session.commentsCount,
                                            ].join(' '),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          if (session.comments.firstOrNull
                                              case final comment?) ...[
                                            const SizedBox(height: 8),
                                            VideoCommentRow(
                                              comment: comment,
                                              preview: true,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        for (final video in session.related)
                          Builder(
                            builder: (_) {
                              final avatarUrl =
                                  (video.track.channelAvatar?.isNotEmpty == true
                                      ? video.track.channelAvatar
                                      : null) ??
                                  (video.track.channelUrl == null
                                      ? null
                                      : session.relatedAvatars[video
                                            .track
                                            .channelUrl!]);
                              if (avatarUrl == null &&
                                  video.track.channelUrl != null) {
                                session.ensureRelatedAvatar(
                                  video.track.channelUrl,
                                );
                              }
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: VideoFeedCard(
                                  track: video.track,
                                  channelAvatar: avatarUrl,
                                  line1: video.line1,
                                  line2: video.line2,
                                  onTap: () => onSelectVideo(video.track),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _VideoAction extends StatelessWidget {
  const _VideoAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      PlayerCircleButton(
        icon: icon,
        tooltip: label,
        onTap: onTap,
        selected: selected,
        size: 48,
      ),
      const SizedBox(height: 6),
      Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: onTap == null
              ? Theme.of(context).disabledColor
              : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

class VideoPlayerViewport extends StatefulWidget {
  const VideoPlayerViewport({
    super.key,
    required this.session,
    required this.surface,
    required this.onFullscreen,
    required this.onSwipeDown,
    this.fullscreen = false,
  });

  final VideoWatchSession session;
  final Widget surface;
  final VoidCallback onFullscreen;
  final bool fullscreen;
  final VoidCallback onSwipeDown;

  @override
  State<VideoPlayerViewport> createState() => _VideoPlayerViewportState();
}

class _VideoPlayerViewportState extends State<VideoPlayerViewport> {
  bool _controlsVisible = false;
  double _verticalDrag = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onVerticalDragStart: (_) => _verticalDrag = 0,
    onVerticalDragUpdate: (details) => _verticalDrag += details.delta.dy,
    onVerticalDragEnd: (details) {
      if (_verticalDrag >= 36 ||
          (_verticalDrag > 0 && (details.primaryVelocity ?? 0) > 260)) {
        widget.onSwipeDown();
      }
    },
    child: Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(child: widget.surface),
        GestureDetector(
          key: const Key('video-surface-tap'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _controlsVisible = !_controlsVisible),
        ),
        if (_controlsVisible) ...[
          Center(child: VideoPlaybackButton(session: widget.session)),
          Positioned(
            right: 8,
            bottom: 8,
            child: PlayerCircleButton(
              tooltip: widget.fullscreen ? '전체화면 닫기' : '전체화면',
              onTap: widget.onFullscreen,
              onMedia: true,
              icon: widget.fullscreen
                  ? Icons.fullscreen_exit_rounded
                  : Icons.fullscreen_rounded,
            ),
          ),
        ],
      ],
    ),
  );
}

class VideoPlaybackButton extends StatelessWidget {
  const VideoPlaybackButton({
    super.key,
    required this.session,
    this.compact = false,
  });

  final VideoWatchSession session;
  final bool compact;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (context, _) {
      final playing = session.playing;
      return PlayerCircleButton(
        tooltip: compact
            ? (playing ? 'PiP 일시정지' : 'PiP 재생')
            : (playing ? '영상 일시정지' : '영상 재생'),
        onTap: () => unawaited(session.togglePlayback()),
        onMedia: true,
        size: compact ? 32 : 64,
        iconSize: compact ? 19 : 42,
        icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
      );
    },
  );
}

class VideoCommentRow extends StatelessWidget {
  const VideoCommentRow({
    super.key,
    required this.comment,
    this.preview = false,
  });
  final VideoComment comment;
  final bool preview;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Avatar(url: comment.avatar, size: 30),
      const SizedBox(width: 9),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!preview && comment.author != null)
              Text(
                comment.author!,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            Text(
              comment.text,
              maxLines: preview ? 2 : null,
              overflow: preview ? TextOverflow.ellipsis : null,
            ),
          ],
        ),
      ),
    ],
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({super.key, required this.url, this.size = 40});
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipOval(
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: url == null || url!.isEmpty
            ? Icon(Icons.person_outline, size: size * 0.48)
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(Icons.person_outline, size: size * 0.48),
              ),
      ),
    ),
  );
}

class VideoFeedCard extends StatelessWidget {
  const VideoFeedCard({
    super.key,
    required this.track,
    required this.onTap,
    this.channelAvatar,
    this.line1,
    this.line2,
    this.trailing,
  });

  final TrackItem track;
  final String? channelAvatar;
  final String? line1;
  final String? line2;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final subtitleStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final subtitleParts =
        [
              (text: track.artist, allowBareViews: false),
              if (line1 != null) (text: line1!, allowBareViews: true),
              if (line2 != null) (text: line2!, allowBareViews: true),
            ]
            .expand(
              (line) => line.text
                  .split(RegExp(r'\s*[·•]\s*'))
                  .map(
                    (part) => formatVideoMetadata(
                      part,
                      now: now,
                      viewsPrefix: '▷',
                      allowBareViews:
                          line.allowBareViews &&
                          part.trim() != track.artist.trim(),
                    ),
                  ),
            )
            .where((part) => part.trim().isNotEmpty)
            .toSet()
            .toList(growable: false);
    final subtitle = subtitleParts.join('  ');
    final progress = track.watchedPercent;
    final avatarUrl = (channelAvatar != null && channelAvatar!.isNotEmpty)
        ? channelAvatar
        : track.channelAvatar;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(
                VideoAppearance.radiusOf(context),
              ),
              child: AspectRatio(
                key: ValueKey('video-thumbnail-${track.id}'),
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: track.thumbnail.isEmpty
                          ? track.coverColor
                          : Colors.black,
                    ),
                    if (track.thumbnail.isNotEmpty)
                      Image.network(
                        track.thumbnail,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            ColoredBox(color: track.coverColor),
                      ),
                    if (track.duration.isNotEmpty)
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            child: Text(
                              track.duration,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (progress != null && progress > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: (progress / 100).clamp(0, 1),
                          color: theme.colorScheme.primary,
                          backgroundColor: Colors.white24,
                          minHeight: 3,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(
                    key: ValueKey('video-avatar-${track.id}'),
                    url: avatarUrl,
                    size: 36,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text.rich(
                            TextSpan(
                              children: [
                                for (final (index, part)
                                    in subtitleParts.indexed) ...[
                                  if (index > 0) const TextSpan(text: '  '),
                                  if (part.startsWith('▷')) ...[
                                    WidgetSpan(
                                      alignment: PlaceholderAlignment.middle,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.play_arrow_outlined,
                                            key: ValueKey(
                                              'video-views-icon-${track.id}',
                                            ),
                                            size: 15,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                          Text(
                                            part.substring(1),
                                            style: subtitleStyle,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ] else
                                    TextSpan(text: part),
                                ],
                              ],
                            ),
                            semanticsLabel: subtitle.replaceAll('▷', '조회수 '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: subtitleStyle,
                          ),
                        ],
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

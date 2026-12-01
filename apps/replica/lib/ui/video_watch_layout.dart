import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/library_models.dart';
import '../models/video_watch_models.dart';
import 'video_comments_panel.dart';
import 'video_description_panel.dart';
import 'video_feed_card.dart';
import 'video_player_controls.dart';
import 'video_watch_session.dart';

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

class VideoWatchPane extends StatefulWidget {
  const VideoWatchPane({
    super.key,
    required this.session,
    required this.surface,
    required this.onMinimize,
    required this.onFullscreen,
    required this.onShare,
    required this.onMenu,
    required this.onSave,
    required this.onSelectVideo,
    required this.onRate,
    required this.onSubscribe,
    this.allowSwipeDown = true,
  });
  final VideoWatchSession session;
  final Widget surface;
  final VoidCallback onMinimize,
      onFullscreen,
      onShare,
      onMenu,
      onSave,
      onSubscribe;
  final ValueChanged<TrackItem> onSelectVideo;
  final ValueChanged<String> onRate;
  final bool allowSwipeDown;
  @override
  State<VideoWatchPane> createState() => _VideoWatchPaneState();
}

class _VideoWatchPaneState extends State<VideoWatchPane> {
  VideoWatchPanel? _panel;
  @override
  void initState() {
    super.initState();
    _panel = widget.session.activePanel;
    if (_panel != null) widget.session.dismissPanel = _closePanel;
  }

  void _closePanel() {
    widget.session.dismissPanel = null;
    widget.session.activePanel = null;
    setState(() => _panel = null);
  }

  void _openPanel(VideoWatchPanel panel) {
    widget.session.dismissPanel = _closePanel;
    widget.session.activePanel = panel;
    setState(() => _panel = panel);
  }

  @override
  void dispose() {
    if (widget.session.dismissPanel == _closePanel) {
      widget.session.dismissPanel = null;
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(VideoWatchPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      if (oldWidget.session.dismissPanel == _closePanel) {
        oldWidget.session.dismissPanel = null;
      }
      _panel = widget.session.activePanel;
      if (_panel != null) widget.session.dismissPanel = _closePanel;
    }
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final keyboard = MediaQuery.viewInsetsOf(context).bottom.clamp(
            0.0,
            (constraints.maxHeight - 160).clamp(0, double.infinity),
          );
          final available = constraints.maxHeight - keyboard;
          final playerHeight = (constraints.maxWidth * 9 / 16).clamp(
            0.0,
            available * (_panel == null ? .65 : .4),
          );
          final player = VideoPlayerViewport(
            session: widget.session,
            surface: widget.surface,
            onFullscreen: widget.onFullscreen,
            onSwipeDown: widget.allowSwipeDown ? widget.onMinimize : () {},
            onMinimize: widget.onMinimize,
            onNext: () {
              final next = widget.session.related.firstOrNull;
              if (next != null) widget.onSelectVideo(next.track);
            },
          );
          final content = AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, animation) => SlideTransition(
              position: animation.drive(
                Tween(begin: const Offset(0, .15), end: Offset.zero),
              ),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: switch (_panel) {
              VideoWatchPanel.details => VideoDescriptionPanel(
                key: ValueKey('details-${widget.session.track.id}'),
                session: widget.session,
                onClose: _closePanel,
              ),
              VideoWatchPanel.comments => VideoCommentsPanel(
                key: ValueKey('comments-${widget.session.track.id}'),
                session: widget.session,
                onClose: _closePanel,
              ),
              null => _buildOverview(context),
            },
          );
          final sideBySide =
              _panel != null && constraints.maxWidth >= 600 && available < 420;
          return Padding(
            padding: EdgeInsets.only(bottom: keyboard.toDouble()),
            child: sideBySide
                ? Row(
                    key: const Key('video-panel-side-by-side'),
                    children: [
                      Expanded(flex: 5, child: player),
                      Expanded(flex: 6, child: content),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: playerHeight, child: player),
                      Expanded(child: content),
                    ],
                  ),
          );
        },
      ),
    ),
  );

  Widget _buildOverview(BuildContext context) => ListenableBuilder(
    key: const Key('video-overview'),
    listenable: widget.session.contentChanges,
    builder: (context, _) {
      final video = widget.session;
      final theme = Theme.of(context);
      final caption = theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      );
      return ListView(
        key: PageStorageKey('watch-details-${video.track.id}'),
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewPaddingOf(context).bottom + 16,
        ),
        children: [
          InkWell(
            key: const Key('video-title-details'),
            onTap: () => _openPanel(VideoWatchPanel.details),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
              child: Text(
                video.displayTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 19,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    [...video.displayMetadata, ...video.tags].join('  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: caption,
                  ),
                ),
                TextButton(
                  key: const Key('video-details-more'),
                  onPressed: () => _openPanel(VideoWatchPanel.details),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurface,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(48, 36),
                  ),
                  child: const Text('더보기'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                VideoChannelAvatar(url: video.avatar, size: 32),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    video.displayChannel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (video.displaySubscribers?.isNotEmpty == true) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      video.displaySubscribers!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: caption,
                    ),
                  ),
                ],
                const Spacer(),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  key: const Key('video-subscription'),
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    minimumSize: const Size(56, 34),
                  ),
                  onPressed:
                      video.updatingSubscription || video.subscribed == null
                      ? null
                      : widget.onSubscribe,
                  child: Text(video.subscribed == true ? '구독 해제' : '구독'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Material(
                    color: theme.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _VideoPill(
                          tooltip: '좋아요',
                          icon: video.rating == 'LIKE'
                              ? Icons.thumb_up_rounded
                              : Icons.thumb_up_outlined,
                          label: video.displayedLikes ?? '좋아요',
                          transparent: true,
                          onTap: video.updatingRating || !video.canRate('LIKE')
                              ? null
                              : () => widget.onRate('LIKE'),
                        ),
                        SizedBox(
                          height: 18,
                          child: VerticalDivider(
                            width: 1,
                            color: theme.dividerColor,
                          ),
                        ),
                        IconButton(
                          tooltip: '싫어요',
                          onPressed:
                              video.updatingRating || !video.canRate('DISLIKE')
                              ? null
                              : () => widget.onRate('DISLIKE'),
                          icon: Icon(
                            video.rating == 'DISLIKE'
                                ? Icons.thumb_down_rounded
                                : Icons.thumb_down_outlined,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _VideoPill(
                    icon: Icons.reply_rounded,
                    label: '공유',
                    onTap: widget.onShare,
                  ),
                  const SizedBox(width: 8),
                  _VideoPill(
                    key: const Key('video-save-button'),
                    icon: Icons.bookmark_border_rounded,
                    label: '저장',
                    onTap: widget.onSave,
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: '영상 메뉴',
                    onPressed: widget.onMenu,
                    icon: const Icon(Icons.more_vert_rounded),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 22),
            child: Material(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('video-comments-open'),
                onTap: () => _openPanel(VideoWatchPanel.comments),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            '댓글',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 6),
                          Text(video.commentsCount ?? '', style: caption),
                          const Spacer(),
                          const Icon(Icons.unfold_more_rounded, size: 18),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          VideoChannelAvatar(
                            url: video.comments.firstOrNull?.avatar,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              video.comments.firstOrNull?.text ??
                                  (video.loadingComments
                                      ? '댓글을 불러오는 중입니다.'
                                      : '댓글 보기'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          for (final item in video.related)
            Builder(
              builder: (_) {
                final avatar =
                    item.track.channelAvatar ??
                    video.relatedAvatars[item.track.channelUrl];
                if (avatar == null && item.track.channelUrl != null) {
                  video.ensureRelatedAvatar(item.track.channelUrl);
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                  child: VideoFeedCard(
                    track: item.track,
                    channelAvatar: avatar,
                    line1: item.line1,
                    line2: item.line2,
                    onTap: () => widget.onSelectVideo(item.track),
                  ),
                );
              },
            ),
        ],
      );
    },
  );
}

class _VideoPill extends StatelessWidget {
  const _VideoPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.transparent = false,
    this.tooltip,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool transparent;
  final String? tooltip;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? label,
    child: Material(
      color: transparent
          ? Colors.transparent
          : Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: onTap == null ? Theme.of(context).disabledColor : null,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: onTap == null ? Theme.of(context).disabledColor : null,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

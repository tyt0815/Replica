import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/library_models.dart';
import '../models/video_watch_models.dart';
import '../theme/replica_theme.dart';
import 'video_comments_panel.dart';
import 'video_description_panel.dart';
import 'video_feed_card.dart';
import 'video_player_controls.dart';
import 'video_playlist_panel.dart';
import 'video_watch_session.dart';

class InlineVideoSurface extends StatefulWidget {
  const InlineVideoSurface({super.key, required this.session});
  final VideoWatchSession session;

  @override
  State<InlineVideoSurface> createState() => _InlineVideoSurfaceState();
}

class _InlineVideoSurfaceState extends State<InlineVideoSurface> {
  static const _hostChannel = MethodChannel(
    'io.replicamedia.replica/inline-video-host',
  );
  static int _nextViewId = 1;

  int? _viewId;
  int _lastWidthDp = 0;
  int _lastHeightDp = 0;
  double _lastDpr = 0;

  @override
  void initState() {
    super.initState();
    _attachSession(widget.session);
  }

  @override
  void didUpdateWidget(InlineVideoSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      _detachSession();
      _attachSession(widget.session);
    }
  }

  void _attachSession(VideoWatchSession session) {
    if (!Platform.isAndroid) return;
    final viewId = _nextViewId++;
    _viewId = viewId;
    _lastWidthDp = 0;
    _lastHeightDp = 0;
    _lastDpr = 0;
    session.bindPlayer(viewId);
    unawaited(_createNativePlayer(viewId, session));
  }

  Future<void> _createNativePlayer(
    int viewId,
    VideoWatchSession session,
  ) async {
    try {
      final settings = await session.playbackSettings;
      if (!mounted || _viewId != viewId) return;
      if (settings != null) {
        session.preferredQuality = settings.$1;
        session.initialPositionMs = settings.$2;
      }
      final startPositionMs =
          !session.track.isLive && (session.initialPositionMs ?? 0) >= 3000
          ? session.initialPositionMs!
          : 0;
      session.nativeStartPositionMs = startPositionMs;
      await _hostChannel.invokeMethod<Object?>('create', {
        'view_id': viewId,
        'video_id': session.track.id,
        if (session.preferredQuality != null)
          'preferred_quality': session.preferredQuality,
        if (session.wifiQuality != null) 'wifi_quality': session.wifiQuality,
        if (session.mobileQuality != null)
          'mobile_quality': session.mobileQuality,
        if (startPositionMs > 0) 'start_position_ms': startPositionMs,
      });
      if (mounted &&
          _viewId == viewId &&
          _lastWidthDp > 0 &&
          _lastHeightDp > 0) {
        await session.command('setViewport', {
          'widthDp': _lastWidthDp,
          'heightDp': _lastHeightDp,
          if (_lastDpr > 0) 'dpr': _lastDpr,
        });
      }
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  void _detachSession() {
    final viewId = _viewId;
    _viewId = null;
    if (viewId == null || !Platform.isAndroid) return;
    unawaited(_disposeNativePlayer(viewId));
  }

  Future<void> _disposeNativePlayer(int viewId) async {
    try {
      await _hostChannel.invokeMethod<Object?>('dispose', {'view_id': viewId});
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  void _reportViewport(double width, double height, double dpr) {
    final w = width.round();
    final h = height.round();
    final roundedDpr = (dpr * 100).round() / 100.0;
    if (w <= 0 ||
        h <= 0 ||
        (w == _lastWidthDp && h == _lastHeightDp && roundedDpr == _lastDpr)) {
      return;
    }
    _lastWidthDp = w;
    _lastHeightDp = h;
    _lastDpr = roundedDpr;
    unawaited(
      widget.session.command('setViewport', {
        'widthDp': w,
        'heightDp': h,
        if (roundedDpr > 0) 'dpr': roundedDpr,
      }),
    );
  }

  @override
  void dispose() {
    _detachSession();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) return const ColoredBox(color: Colors.black);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth.isFinite && constraints.maxHeight.isFinite) {
          _reportViewport(constraints.maxWidth, constraints.maxHeight, dpr);
        }
        return InlineVideoMirror(
          session: widget.session,
          fallback: const ColoredBox(color: Colors.black),
        );
      },
    );
  }
}

class InlineVideoMirror extends StatelessWidget {
  const InlineVideoMirror({
    super.key,
    required this.session,
    required this.fallback,
  });
  final VideoWatchSession session;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) return fallback;
    return ListenableBuilder(
      listenable: session.videoSurface,
      builder: (context, _) {
        final (id, aspect) = session.videoSurface.value;
        if (id == null) return fallback;
        return ColoredBox(
          color: Colors.black,
          child: Center(
            child: AspectRatio(
              aspectRatio: aspect,
              child: Texture(
                textureId: id,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        );
      },
    );
  }
}

class VideoWatchPane extends StatefulWidget {
  const VideoWatchPane({
    super.key,
    required this.session,
    required this.surface,
    required this.onMinimize,
    required this.onFullscreen,
    required this.onShare,
    required this.onSave,
    required this.onSelectVideo,
    required this.onRate,
    required this.onSubscribe,
    this.onOpenChannel,
    this.allowSwipeDown = true,
    this.sheetProgress,
    this.onDragMinimizeStart,
    this.onDragMinimizeUpdate,
    this.onDragMinimizeEnd,
    this.playlistQueue,
    this.onSelectPlaylistIndex,
    this.onTogglePlaylistRepeat,
    this.onTogglePlaylistShuffle,
  });
  final VideoWatchSession session;
  final Widget surface;
  final VoidCallback onMinimize, onFullscreen, onShare, onSave, onSubscribe;
  final ValueChanged<TrackItem> onSelectVideo;
  final ValueChanged<String> onRate;
  final void Function(String url, String title, String? avatar)? onOpenChannel;
  final bool allowSwipeDown;
  final ValueListenable<double>? sheetProgress;
  final VoidCallback? onDragMinimizeStart;
  final ValueChanged<double>? onDragMinimizeUpdate;
  final ValueChanged<double>? onDragMinimizeEnd;
  final VideoPlaylistQueue? playlistQueue;
  final ValueChanged<int>? onSelectPlaylistIndex;
  final VoidCallback? onTogglePlaylistRepeat;
  final VoidCallback? onTogglePlaylistShuffle;
  @override
  State<VideoWatchPane> createState() => _VideoWatchPaneState();
}

class _VideoWatchPaneState extends State<VideoWatchPane>
    with SingleTickerProviderStateMixin {
  VideoWatchPanel? _panel;
  VideoWatchPanel? _renderedPanel;
  late final AnimationController _panelController;
  final ScrollController _panelScrollController = ScrollController();
  final ScrollController _overviewScrollController = ScrollController();
  bool _canDragSheet = false;
  bool _draggingSheet = false;
  Offset? _dragStartPos;
  VelocityTracker? _dragVelocity;
  bool _canDragMinimizeOverview = false;
  bool _draggingMinimizeOverview = false;
  Offset? _overviewDragStartPos;
  VelocityTracker? _overviewDragVelocity;

  @override
  void initState() {
    super.initState();
    _panel = widget.session.activePanel;
    _renderedPanel = _panel;
    _panelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 200),
      value: _panel == null ? 0.0 : 1.0,
    )..addStatusListener(_onPanelAnimationStatus);
    if (_panel != null) widget.session.dismissPanel = _closePanel;
  }

  void _onPanelAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _panel == null && mounted) {
      setState(() => _renderedPanel = null);
    }
  }

  void _closePanel() {
    widget.session.dismissPanel = null;
    widget.session.activePanel = null;
    if (_panel == null && _renderedPanel == null) return;
    setState(() => _panel = null);
    if (_panelController.value <= 0.001) {
      setState(() => _renderedPanel = null);
      return;
    }
    unawaited(
      _panelController.animateBack(
        0.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInCubic,
      ),
    );
  }

  void _openPanel(VideoWatchPanel panel) {
    widget.session.dismissPanel = _closePanel;
    widget.session.activePanel = panel;
    setState(() {
      _panel = panel;
      _renderedPanel = panel;
    });
    unawaited(
      _panelController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _onSheetPointerDown(PointerDownEvent event) {
    _draggingSheet = false;
    _dragStartPos = event.localPosition;
    final inHeader = event.localPosition.dy <= 68;
    final atTop =
        !_panelScrollController.hasClients ||
        _panelScrollController.offset <= 0.5;
    _canDragSheet = inHeader || atTop;
    _dragVelocity = VelocityTracker.withKind(event.kind);
    _dragVelocity?.addPosition(event.timeStamp, event.position);
  }

  void _onSheetPointerMove(PointerMoveEvent event, double sheetHeight) {
    if (!_canDragSheet || sheetHeight <= 0) return;
    _dragVelocity?.addPosition(event.timeStamp, event.position);
    if (!_draggingSheet) {
      final start = _dragStartPos;
      if (start == null) return;
      final totalDx = event.localPosition.dx - start.dx;
      final totalDy = event.localPosition.dy - start.dy;
      final inHeader = start.dy <= 68;
      final atTop =
          !_panelScrollController.hasClients ||
          _panelScrollController.offset <= 0.5;
      if (totalDy > 8 &&
          totalDy.abs() > totalDx.abs() * 1.15 &&
          (inHeader || atTop)) {
        _draggingSheet = true;
      } else if (totalDy < -8 && !inHeader) {
        _canDragSheet = false;
        return;
      } else {
        return;
      }
    }
    final next = (_panelController.value - event.delta.dy / sheetHeight).clamp(
      0.0,
      1.0,
    );
    _panelController.value = next;
  }

  void _onSheetPointerEnd() {
    if (!_draggingSheet) {
      _canDragSheet = false;
      _dragStartPos = null;
      _dragVelocity = null;
      return;
    }
    final velocityY = _dragVelocity?.getVelocity().pixelsPerSecond.dy ?? 0.0;
    _draggingSheet = false;
    _canDragSheet = false;
    _dragStartPos = null;
    _dragVelocity = null;
    if (_panelController.value < 0.72 || velocityY > 520) {
      _closePanel();
    } else {
      unawaited(
        _panelController.animateTo(
          1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  void _onOverviewPointerDown(PointerDownEvent event) {
    _draggingMinimizeOverview = false;
    _overviewDragStartPos = event.position;
    final atTop =
        !_overviewScrollController.hasClients ||
        _overviewScrollController.offset <= 0.5;
    _canDragMinimizeOverview =
        widget.allowSwipeDown &&
        _panel == null &&
        _renderedPanel == null &&
        atTop;
    _overviewDragVelocity = VelocityTracker.withKind(event.kind);
    _overviewDragVelocity?.addPosition(event.timeStamp, event.position);
  }

  void _onOverviewPointerMove(PointerMoveEvent event) {
    if (!_canDragMinimizeOverview) return;
    _overviewDragVelocity?.addPosition(event.timeStamp, event.position);
    final start = _overviewDragStartPos;
    if (start == null) return;
    final totalDx = event.position.dx - start.dx;
    final totalDy = event.position.dy - start.dy;
    if (!_draggingMinimizeOverview) {
      final atTop =
          !_overviewScrollController.hasClients ||
          _overviewScrollController.offset <= 0.5;
      if (totalDy > 8 && totalDy.abs() > totalDx.abs() * 1.15 && atTop) {
        _draggingMinimizeOverview = true;
        widget.onDragMinimizeStart?.call();
      } else if (totalDy < -8 || !atTop) {
        _canDragMinimizeOverview = false;
        return;
      } else {
        return;
      }
    }
    if (totalDy > 0) {
      widget.onDragMinimizeUpdate?.call(totalDy);
    } else {
      widget.onDragMinimizeUpdate?.call(0.0);
    }
  }

  void _onOverviewPointerEnd() {
    if (!_draggingMinimizeOverview) {
      _canDragMinimizeOverview = false;
      _overviewDragStartPos = null;
      _overviewDragVelocity = null;
      return;
    }
    final velocityY =
        _overviewDragVelocity?.getVelocity().pixelsPerSecond.dy ?? 0.0;
    _draggingMinimizeOverview = false;
    _canDragMinimizeOverview = false;
    _overviewDragStartPos = null;
    _overviewDragVelocity = null;
    if (widget.onDragMinimizeEnd != null) {
      widget.onDragMinimizeEnd!(velocityY);
    } else if (velocityY > 280) {
      widget.onMinimize();
    }
  }

  @override
  void dispose() {
    if (widget.session.dismissPanel == _closePanel) {
      widget.session.dismissPanel = null;
    }
    _panelController.removeStatusListener(_onPanelAnimationStatus);
    _panelController.dispose();
    _panelScrollController.dispose();
    _overviewScrollController.dispose();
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
      _renderedPanel = _panel;
      _panelController.value = _panel == null ? 0.0 : 1.0;
      if (_panel != null) widget.session.dismissPanel = _closePanel;
    }
  }

  Widget _buildActivePanel(VideoWatchPanel panel) => switch (panel) {
    VideoWatchPanel.details => VideoDescriptionPanel(
      key: ValueKey('details-${widget.session.track.id}'),
      session: widget.session,
      onClose: _closePanel,
      scrollController: _panelScrollController,
    ),
    VideoWatchPanel.comments => VideoCommentsPanel(
      key: ValueKey('comments-${widget.session.track.id}'),
      session: widget.session,
      onClose: _closePanel,
      scrollController: _panelScrollController,
    ),
    VideoWatchPanel.playlist =>
      widget.playlistQueue == null
          ? const SizedBox.shrink()
          : VideoPlaylistPanel(
              key: ValueKey('playlist-${widget.playlistQueue!.id}'),
              queue: widget.playlistQueue!,
              onClose: _closePanel,
              onSelectIndex: (index) =>
                  widget.onSelectPlaylistIndex?.call(index),
              onToggleRepeat: () => widget.onTogglePlaylistRepeat?.call(),
              onToggleShuffle: () => widget.onTogglePlaylistShuffle?.call(),
              scrollController: _panelScrollController,
            ),
  };

  Widget _buildStatusBarBackdrop(double topInset, Color color) {
    final progress = widget.sheetProgress;
    if (progress == null) {
      return ColoredBox(
        color: color,
        child: SizedBox(height: topInset, width: double.infinity),
      );
    }
    return ValueListenableBuilder<double>(
      valueListenable: progress,
      builder: (context, value, _) => ColoredBox(
        key: const Key('video-status-bar-backdrop'),
        color: value >= 0.999 ? color : Colors.transparent,
        child: SizedBox(height: topInset, width: double.infinity),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final scaffoldColor = Theme.of(context).scaffoldBackgroundColor;
    return Material(
      color: Colors.transparent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fullAvailable = (constraints.maxHeight - topInset).clamp(
            0.0,
            double.infinity,
          );
          final playerHeight = (constraints.maxWidth * 9 / 16).clamp(
            0.0,
            fullAvailable * .65,
          );
          final sideBySide =
              _renderedPanel != null &&
              constraints.maxWidth >= 600 &&
              fullAvailable < 420;
          final keyboard = MediaQuery.viewInsetsOf(context).bottom.clamp(
            0.0,
            ((sideBySide ? fullAvailable : fullAvailable - playerHeight) - 80)
                .clamp(0.0, double.infinity),
          );
          final overview = Listener(
            onPointerDown: _onOverviewPointerDown,
            onPointerMove: _onOverviewPointerMove,
            onPointerUp: (_) => _onOverviewPointerEnd(),
            onPointerCancel: (_) => _onOverviewPointerEnd(),
            child: RepaintBoundary(child: _buildOverview(context)),
          );
          final lowerArea = ColoredBox(
            color: scaffoldColor,
            child: Padding(
              padding: EdgeInsets.only(bottom: keyboard.toDouble()),
              child: LayoutBuilder(
                builder: (context, areaConstraints) => Stack(
                  fit: StackFit.expand,
                  children: [
                    overview,
                    if (widget.playlistQueue case final queue?)
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: MediaQuery.viewPaddingOf(context).bottom + 6,
                        child: VideoPlaylistDockBar(
                          queue: queue,
                          onOpen: () => _openPanel(VideoWatchPanel.playlist),
                        ),
                      ),
                    if (_renderedPanel case final activePanel?)
                      AnimatedBuilder(
                        animation: _panelController,
                        builder: (context, child) {
                          final offsetY = (1.0 - _panelController.value).clamp(
                            0.0,
                            1.0,
                          );
                          return FractionalTranslation(
                            translation: Offset(0, offsetY),
                            child: child,
                          );
                        },
                        child: Listener(
                          onPointerDown: _onSheetPointerDown,
                          onPointerMove: (event) => _onSheetPointerMove(
                            event,
                            areaConstraints.maxHeight,
                          ),
                          onPointerUp: (_) => _onSheetPointerEnd(),
                          onPointerCancel: (_) => _onSheetPointerEnd(),
                          child: RepaintBoundary(
                            child: _buildActivePanel(activePanel),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
          return VideoPlayerViewport(
            session: widget.session,
            surface: widget.surface,
            onFullscreen: widget.onFullscreen,
            onSwipeDown: widget.allowSwipeDown ? widget.onMinimize : () {},
            onMinimize: widget.onMinimize,
            onDragMinimizeStart: widget.allowSwipeDown
                ? widget.onDragMinimizeStart
                : null,
            onDragMinimizeUpdate: widget.allowSwipeDown
                ? widget.onDragMinimizeUpdate
                : null,
            onDragMinimizeEnd: widget.allowSwipeDown
                ? widget.onDragMinimizeEnd
                : null,
            layoutBuilder: (player, seekBar) => sideBySide
                ? Column(
                    children: [
                      if (topInset > 0)
                        _buildStatusBarBackdrop(topInset, scaffoldColor),
                      Expanded(
                        child: ColoredBox(
                          color: scaffoldColor,
                          child: Row(
                            key: const Key('video-panel-side-by-side'),
                            children: [
                              Expanded(
                                flex: 5,
                                child: Stack(
                                  children: [
                                    Positioned.fill(bottom: 15, child: player),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: seekBar,
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(flex: 6, child: lowerArea),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Stack(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (topInset > 0)
                            _buildStatusBarBackdrop(topInset, scaffoldColor),
                          SizedBox(height: playerHeight, child: player),
                          Expanded(child: lowerArea),
                        ],
                      ),
                      Positioned(
                        top: topInset + playerHeight - 15,
                        left: 0,
                        right: 0,
                        child: seekBar,
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _buildOverview(BuildContext context) => ListenableBuilder(
    key: const Key('video-overview'),
    listenable: widget.session.contentChanges,
    builder: (context, _) {
      final video = widget.session;
      final theme = Theme.of(context);
      final caption = theme.textTheme.bodySmall?.copyWith(
        fontSize: ReplicaFontSize.meta,
        color: theme.colorScheme.onSurfaceVariant,
      );
      final channelUrl = video.channelId != null && video.channelId!.isNotEmpty
          ? '/channel/${video.channelId}'
          : video.track.channelUrl;
      final bottomPadding =
          MediaQuery.viewPaddingOf(context).bottom +
          14 +
          (widget.playlistQueue != null ? 76 : 0);
      return CustomScrollView(
        key: PageStorageKey('watch-details-${video.track.id}'),
        controller: _overviewScrollController,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: Text(
                    video.displayTitle,
                    key: const Key('video-title'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: ReplicaFontSize.videoTitle,
                      height: 1.22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 6, 0),
                  child: Row(
                    children: [
                      Flexible(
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
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: theme.colorScheme.onSurface,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(40, 24),
                          textStyle: const TextStyle(
                            fontSize: ReplicaFontSize.meta,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('더보기'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap:
                              channelUrl != null && widget.onOpenChannel != null
                              ? () => widget.onOpenChannel!(
                                  channelUrl,
                                  video.displayChannel,
                                  video.avatar,
                                )
                              : null,
                          child: Row(
                            children: [
                              VideoChannelAvatar(url: video.avatar, size: 32),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        video.displayChannel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: ReplicaFontSize.body,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (video.displaySubscribers?.isNotEmpty ==
                                        true) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        video.displaySubscribers!,
                                        style: caption,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        key: const Key('video-subscription'),
                        style: FilledButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          backgroundColor: video.subscribed == true
                              ? theme.colorScheme.surfaceContainerHigh
                              : null,
                          foregroundColor: video.subscribed == true
                              ? theme.colorScheme.onSurface
                              : null,
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          minimumSize: const Size(50, 30),
                          textStyle: const TextStyle(
                            fontSize: ReplicaFontSize.action,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed:
                            video.updatingSubscription ||
                                video.subscribed == null
                            ? null
                            : widget.onSubscribe,
                        child: Text(video.subscribed == true ? '구독 취소' : '구독'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Material(
                          color: theme.colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(20),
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
                                onTap:
                                    video.updatingRating ||
                                        !video.canRate('LIKE')
                                    ? null
                                    : () => widget.onRate('LIKE'),
                              ),
                              SizedBox(
                                height: 15,
                                child: VerticalDivider(
                                  width: 1,
                                  color: theme.dividerColor,
                                ),
                              ),
                              IconButton(
                                tooltip: '싫어요',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 34,
                                  height: 34,
                                ),
                                onPressed:
                                    video.updatingRating ||
                                        !video.canRate('DISLIKE')
                                    ? null
                                    : () => widget.onRate('DISLIKE'),
                                icon: Icon(
                                  video.rating == 'DISLIKE'
                                      ? Icons.thumb_down_rounded
                                      : Icons.thumb_down_outlined,
                                  size: 17,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        _VideoPill(
                          icon: Icons.reply_rounded,
                          label: '공유',
                          onTap: widget.onShare,
                        ),
                        const SizedBox(width: 6),
                        _VideoPill(
                          key: const Key('video-save-button'),
                          icon: Icons.bookmark_border_rounded,
                          label: '저장',
                          onTap: widget.onSave,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Material(
                    color: theme.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const Key('video-comments-open'),
                      onTap: () => _openPanel(VideoWatchPanel.comments),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  '댓글',
                                  style: TextStyle(
                                    fontSize: ReplicaFontSize.bodyCompact,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(video.commentsCount ?? '', style: caption),
                                const Spacer(),
                                const Icon(Icons.unfold_more_rounded, size: 16),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                VideoChannelAvatar(
                                  url: video.comments.firstOrNull?.avatar,
                                  size: 22,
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
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: ReplicaFontSize.meta,
                                    ),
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
              ],
            ),
          ),
          SliverList.builder(
            itemCount: video.related.length,
            itemBuilder: (context, index) {
              final item = video.related[index];
              Widget buildCard(String? avatar) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VideoFeedCard(
                  track: item.track,
                  channelAvatar: avatar,
                  line1: item.line1,
                  line2: item.line2,
                  onTap: () => widget.onSelectVideo(item.track),
                  onChannelTap:
                      item.track.channelUrl != null &&
                          widget.onOpenChannel != null
                      ? () => widget.onOpenChannel!(
                          item.track.channelUrl!,
                          item.track.artist,
                          avatar,
                        )
                      : null,
                ),
              );
              final directAvatar = item.track.channelAvatar;
              final relatedChannelUrl = item.track.channelUrl?.trim();
              if ((directAvatar != null && directAvatar.isNotEmpty) ||
                  relatedChannelUrl == null ||
                  relatedChannelUrl.isEmpty) {
                return buildCard(directAvatar);
              }
              final avatarListenable = video.relatedAvatarListenable(
                relatedChannelUrl,
              );
              if (avatarListenable.value == null) {
                video.ensureRelatedAvatar(relatedChannelUrl);
              }
              return ValueListenableBuilder<String?>(
                valueListenable: avatarListenable,
                builder: (_, avatar, _) => buildCard(avatar),
              );
            },
          ),
          SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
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
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 17,
                color: onTap == null ? Theme.of(context).disabledColor : null,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: ReplicaFontSize.meta,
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

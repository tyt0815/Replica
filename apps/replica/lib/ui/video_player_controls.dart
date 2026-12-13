import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models/video_storyboard.dart';
import '../models/video_watch_models.dart';
import 'player_circle_button.dart';
import 'replica_window.dart';
import 'video_feed_card.dart';
import 'video_watch_session.dart';

class VideoPlayerViewport extends StatefulWidget {
  const VideoPlayerViewport({
    super.key,
    required this.session,
    required this.surface,
    required this.onFullscreen,
    required this.onSwipeDown,
    this.fullscreen = false,
    this.onMinimize,
    this.onDragMinimizeStart,
    this.onDragMinimizeUpdate,
    this.onDragMinimizeEnd,
    this.layoutBuilder,
  });

  final VideoWatchSession session;
  final Widget surface;
  final VoidCallback onFullscreen;
  final VoidCallback onSwipeDown;
  final bool fullscreen;
  final VoidCallback? onMinimize;
  final VoidCallback? onDragMinimizeStart;
  final ValueChanged<double>? onDragMinimizeUpdate;
  final ValueChanged<double>? onDragMinimizeEnd;
  final Widget Function(Widget player, Widget seekBar)? layoutBuilder;

  @override
  State<VideoPlayerViewport> createState() => _VideoPlayerViewportState();
}

class _VideoPlayerViewportState extends State<VideoPlayerViewport>
    with SingleTickerProviderStateMixin {
  bool _controlsVisible = false;
  bool _sheetOpen = false;
  double _verticalDrag = 0;
  bool _draggingMinimize = false;
  bool _draggingFullscreen = false;
  late final AnimationController _fsDragController;
  final ValueNotifier<double?> _dragPosition = ValueNotifier<double?>(null);
  late Listenable _progressListenable;
  bool _wasPlaying = false;
  int _seekDirection = 0;
  int _seekAccumulatedSeconds = 0;
  int _lastTapSide = 0;
  double? _holdOriginalSpeed;
  Timer? _hideTimer;
  Timer? _feedbackTimer;
  Timer? _singleTapTimer;

  @override
  void initState() {
    super.initState();
    _fsDragController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 0.0,
    );
    _wasPlaying = widget.session.playing;
    _controlsVisible = !_wasPlaying;
    _progressListenable = Listenable.merge([widget.session, _dragPosition]);
    widget.session.addListener(_onSessionChanged);
  }

  @override
  void didUpdateWidget(VideoPlayerViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      _restoreHoldSpeed(session: oldWidget.session, notify: false);
      oldWidget.session.removeListener(_onSessionChanged);
      widget.session.addListener(_onSessionChanged);
      _wasPlaying = widget.session.playing;
      _controlsVisible = !_wasPlaying;
      _dragPosition.value = null;
      _progressListenable = Listenable.merge([widget.session, _dragPosition]);
      _seekDirection = 0;
      _seekAccumulatedSeconds = 0;
      _hideTimer?.cancel();
      _feedbackTimer?.cancel();
      _singleTapTimer?.cancel();
      _singleTapTimer = null;
      _armHideTimer();
    }
    if (oldWidget.fullscreen != widget.fullscreen) {
      _restoreHoldSpeed(notify: false);
      _draggingFullscreen = false;
      _fsDragController.value = 0.0;
    }
  }

  void _onSessionChanged() {
    final playing = widget.session.playing;
    if (playing != _wasPlaying) {
      _wasPlaying = playing;
      if (playing) {
        _armHideTimer();
      } else {
        _hideTimer?.cancel();
        setState(() => _controlsVisible = true);
      }
    }
    if (widget.session.ended && !_controlsVisible && mounted) {
      setState(() => _controlsVisible = true);
    }
  }

  void _armHideTimer() {
    _hideTimer?.cancel();
    if (!_controlsVisible ||
        !widget.session.playing ||
        _sheetOpen ||
        _dragPosition.value != null ||
        _holdOriginalSpeed != null) {
      return;
    }
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _controlsVisible = false);
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    _armHideTimer();
  }

  void _startHoldSpeed(LongPressStartDetails _) {
    if (_holdOriginalSpeed != null || _sheetOpen) return;
    _singleTapTimer?.cancel();
    _singleTapTimer = null;
    _hideTimer?.cancel();
    setState(() => _holdOriginalSpeed = widget.session.speed);
    unawaited(
      widget.session.command('setSpeed', {'speed': 2.0, 'temporary': true}),
    );
  }

  void _restoreHoldSpeed({VideoWatchSession? session, bool notify = true}) {
    final original = _holdOriginalSpeed;
    if (original == null) return;
    _holdOriginalSpeed = null;
    if (notify && mounted) setState(() {});
    unawaited(
      (session ?? widget.session).command('setSpeed', {
        'speed': original,
        'temporary': true,
      }),
    );
    if (notify) _armHideTimer();
  }

  void _navigate(VoidCallback action) {
    _restoreHoldSpeed(notify: false);
    action();
  }

  void _handleSurfaceTapUp(TapUpDetails details, double width) {
    if (_holdOriginalSpeed != null) return;
    final fraction = details.localPosition.dx / width;
    if (fraction >= 0.35 && fraction <= 0.65) {
      _singleTapTimer?.cancel();
      _singleTapTimer = null;
      if (_seekDirection != 0) {
        _feedbackTimer?.cancel();
        _seekDirection = 0;
        _seekAccumulatedSeconds = 0;
      }
      _toggleControls();
      return;
    }
    final side = details.localPosition.dx < width / 2 ? -1 : 1;
    if (_seekDirection != 0 && side == _seekDirection) {
      _singleTapTimer?.cancel();
      _singleTapTimer = null;
      _seekByStep(side);
      return;
    }
    if (_singleTapTimer != null && _lastTapSide == side) {
      _singleTapTimer?.cancel();
      _singleTapTimer = null;
      _seekByStep(side);
      return;
    }
    _singleTapTimer?.cancel();
    if (_seekDirection != 0) {
      _feedbackTimer?.cancel();
      setState(() {
        _seekDirection = 0;
        _seekAccumulatedSeconds = 0;
      });
    }
    _lastTapSide = side;
    _singleTapTimer = Timer(const Duration(milliseconds: 230), () {
      _singleTapTimer = null;
      if (mounted) _toggleControls();
    });
  }

  void _seekByStep(int side) {
    final session = widget.session;
    if (!session.seekable) return;
    final nextSeconds = _seekDirection == side
        ? _seekAccumulatedSeconds + 10
        : 10;
    unawaited(session.seekTo(session.positionMs + side * 10000));
    setState(() {
      _seekDirection = side;
      _seekAccumulatedSeconds = nextSeconds;
    });
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(const Duration(milliseconds: 850), () {
      if (mounted) {
        setState(() {
          _seekDirection = 0;
          _seekAccumulatedSeconds = 0;
        });
      }
    });
    _armHideTimer();
  }

  void _startVerticalDrag(DragStartDetails _) {
    _verticalDrag = 0;
    _draggingMinimize = false;
    _draggingFullscreen = false;
  }

  void _updateVerticalDrag(DragUpdateDetails details) {
    _verticalDrag += details.delta.dy;
    if (!widget.fullscreen && widget.onDragMinimizeUpdate != null) {
      if (!_draggingMinimize && !_draggingFullscreen && _verticalDrag > 8) {
        _draggingMinimize = true;
        widget.onDragMinimizeStart?.call();
      }
      if (_draggingMinimize) {
        widget.onDragMinimizeUpdate?.call(_verticalDrag.clamp(0.0, 2000.0));
        return;
      }
    }
    if (!widget.fullscreen) {
      if (!_draggingFullscreen && _verticalDrag < -8) {
        _draggingFullscreen = true;
      }
      if (_draggingFullscreen) {
        _fsDragController.value = (-_verticalDrag / 140.0).clamp(0.0, 1.0);
      }
    } else {
      if (!_draggingFullscreen && _verticalDrag > 8) {
        _draggingFullscreen = true;
      }
      if (_draggingFullscreen) {
        _fsDragController.value = (_verticalDrag / 220.0).clamp(0.0, 1.0);
      }
    }
  }

  void _endVerticalDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_draggingMinimize) {
      _draggingMinimize = false;
      widget.onDragMinimizeEnd?.call(velocity);
      return;
    }
    if (_draggingFullscreen) {
      _draggingFullscreen = false;
      if (!widget.fullscreen) {
        if (_verticalDrag <= -36 || (_verticalDrag < 0 && velocity < -260)) {
          _fsDragController.value = 0.0;
          _navigate(widget.onFullscreen);
        } else {
          unawaited(
            _fsDragController.animateTo(
              0.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
            ),
          );
        }
      } else {
        if (_verticalDrag >= 36 || (_verticalDrag > 0 && velocity > 260)) {
          _fsDragController.value = 0.0;
          _navigate(widget.onFullscreen);
        } else {
          unawaited(
            _fsDragController.animateTo(
              0.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
            ),
          );
        }
      }
      return;
    }
    if (_verticalDrag <= -36 || (_verticalDrag < 0 && velocity < -260)) {
      if (!widget.fullscreen) _navigate(widget.onFullscreen);
    } else if (_verticalDrag >= 36 || (_verticalDrag > 0 && velocity > 260)) {
      if (widget.fullscreen) {
        _navigate(widget.onFullscreen);
      } else {
        _navigate(widget.onSwipeDown);
      }
    }
  }

  Future<void> _openSettings() async {
    _restoreHoldSpeed(notify: false);
    _hideTimer?.cancel();
    setState(() {
      _sheetOpen = true;
      _controlsVisible = true;
    });
    await showReplicaWindow<void>(
      context: context,
      builder: (_) => _VideoSettingsSheet(session: widget.session),
    );
    if (!mounted) return;
    _sheetOpen = false;
    _armHideTimer();
  }

  Future<void> _openChapters() async {
    final session = widget.session;
    if (session.chapters.isEmpty) return;
    final currentChapter = session.currentChapter;
    _hideTimer?.cancel();
    _sheetOpen = true;
    await showReplicaWindow<void>(
      context: context,
      builder: (windowContext) => _PlayerSheetCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text(
                '챕터',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: IconButton(
                tooltip: '닫기',
                onPressed: () => Navigator.pop(windowContext),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
            for (final chapter in session.chapters)
              ListTile(
                minTileHeight: 48,
                leading: Text(videoClock(chapter.startMs)),
                title: Text(
                  chapter.title.isEmpty
                      ? videoClock(chapter.startMs)
                      : chapter.title,
                ),
                selected: chapter == currentChapter,
                onTap: () {
                  unawaited(session.seekTo(chapter.startMs));
                  Navigator.pop(windowContext);
                },
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    _sheetOpen = false;
    _armHideTimer();
  }

  @override
  void dispose() {
    _restoreHoldSpeed(notify: false);
    widget.session.removeListener(_onSessionChanged);
    _hideTimer?.cancel();
    _feedbackTimer?.cancel();
    _singleTapTimer?.cancel();
    _dragPosition.dispose();
    _fsDragController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session.controlsChanges,
    builder: (context, _) {
      final session = widget.session;
      final showControls = _controlsVisible && _holdOriginalSpeed == null;
      final sideInset = widget.fullscreen ? 16.0 : 12.0;
      const controlHeight = 28.0;
      const fullscreenTopInset = 35.0;
      const fullscreenSeekBarBottom = 25.0;
      const fullscreenControlsBottom = 55.0;
      const topGradientHeight = 100.0;
      const topGradientStartAlpha = 0.40;
      final bottomInset = widget.fullscreen
          ? fullscreenControlsBottom
          : (widget.layoutBuilder == null ? 30.0 : 12.0);
      final chapterFractions = session.durationMs > 0
          ? session.chapters
                .map((c) => c.startMs / session.durationMs)
                .where((f) => f > 0.005 && f < 0.995)
                .toList(growable: false)
          : const <double>[];
      final seekBar = ListenableBuilder(
        listenable: _progressListenable,
        builder: (context, _) {
          final maxPosition = session.durationMs > 0
              ? session.durationMs.toDouble()
              : 1.0;
          final position =
              (_dragPosition.value ?? session.positionMs.toDouble()).clamp(
                0.0,
                maxPosition,
              );
          return SizedBox(
            height: 30,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: showControls ? 5.0 : 3.0,
                activeTrackColor: const Color(0xFFFF0035),
                inactiveTrackColor: const Color(0xFF5A5A5A),
                secondaryActiveTrackColor: const Color(0xFF9E9E9E),
                thumbColor: const Color(0xFFFF0035),
                overlayColor: const Color(0x33FF0035),
                thumbShape: RoundSliderThumbShape(
                  enabledThumbRadius: showControls ? 7 : 0,
                  disabledThumbRadius: showControls ? 7 : 0,
                ),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                trackShape: _VideoSeekTrackShape(
                  chapterFractions: chapterFractions,
                ),
              ),
              child: Slider(
                key: const Key('video-seek-slider'),
                padding: EdgeInsets.zero,
                min: 0,
                max: maxPosition,
                value: position,
                secondaryTrackValue: session.bufferedPositionMs
                    .toDouble()
                    .clamp(0.0, maxPosition),
                onChangeStart: !session.seekable
                    ? null
                    : (value) {
                        _hideTimer?.cancel();
                        _dragPosition.value = value;
                      },
                onChanged: !session.seekable
                    ? null
                    : (value) => _dragPosition.value = value,
                onChangeEnd: !session.seekable
                    ? null
                    : (value) {
                        _dragPosition.value = null;
                        unawaited(session.seekTo(value.round()));
                        _armHideTimer();
                      },
              ),
            ),
          );
        },
      );
      final player = GestureDetector(
        onVerticalDragStart: _startVerticalDrag,
        onVerticalDragUpdate: _updateVerticalDrag,
        onVerticalDragEnd: _endVerticalDrag,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            IgnorePointer(child: widget.surface),
            LayoutBuilder(
              builder: (context, constraints) => Listener(
                onPointerUp: (_) => _restoreHoldSpeed(),
                onPointerCancel: (_) => _restoreHoldSpeed(),
                child: RawGestureDetector(
                  key: const Key('video-surface-tap'),
                  behavior: HitTestBehavior.opaque,
                  gestures: <Type, GestureRecognizerFactory>{
                    TapGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          TapGestureRecognizer
                        >(
                          () => TapGestureRecognizer(),
                          (instance) => instance.onTapUp = (details) =>
                              _handleSurfaceTapUp(
                                details,
                                constraints.maxWidth,
                              ),
                        ),
                    LongPressGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          LongPressGestureRecognizer
                        >(
                          () => LongPressGestureRecognizer(
                            duration: const Duration(milliseconds: 220),
                          ),
                          (instance) {
                            instance.onLongPressStart = _startHoldSpeed;
                            instance.onLongPressEnd = (_) =>
                                _restoreHoldSpeed();
                            instance.onLongPressCancel = _restoreHoldSpeed;
                          },
                        ),
                  },
                ),
              ),
            ),
            if (showControls)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: topGradientHeight,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: topGradientStartAlpha),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (!showControls && session.buffering)
              const Center(
                child: SizedBox.square(
                  dimension: 44,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
              ),
            if (session.captionsEnabled)
              Positioned(
                left: 12,
                right: 12,
                bottom: showControls ? (widget.fullscreen ? 112 : 70) : 14,
                child: IgnorePointer(
                  child: ValueListenableBuilder<List<String>>(
                    valueListenable: session.captionText,
                    builder: (_, lines, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final line in lines)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                child: Text(
                                  line,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: widget.fullscreen ? 20 : 14,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            if (showControls) ...[
              Positioned(
                top: widget.fullscreen ? fullscreenTopInset : 4,
                left: widget.fullscreen ? sideInset : 4,
                right: widget.fullscreen ? sideInset : 4,
                child: Row(
                  children: [
                    if (widget.fullscreen)
                      Expanded(
                        child: Row(
                          key: const Key('video-fullscreen-header'),
                          children: [
                            VideoChannelAvatar(url: session.avatar, size: 36),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    session.displayTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    session.displayChannel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                      height: 1.15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const Spacer(),
                    const SizedBox(width: 8),
                    _AutoplayToggle(session: session),
                    const SizedBox(width: 8),
                    IconButton(
                      key: const Key('video-captions-toggle'),
                      tooltip: session.captionTracks.isEmpty
                          ? '자막 없음'
                          : session.captionsEnabled
                          ? '자막 끄기'
                          : '자막 켜기',
                      onPressed: session.captionTracks.isEmpty
                          ? null
                          : () => unawaited(session.toggleCaptions()),
                      icon: Icon(
                        session.captionsEnabled
                            ? Icons.closed_caption_rounded
                            : Icons.closed_caption_outlined,
                        size: 27,
                        color: session.captionTracks.isEmpty
                            ? Colors.white38
                            : Colors.white,
                      ),
                    ),
                    IconButton(
                      key: const Key('video-settings'),
                      tooltip: '영상 설정',
                      onPressed: _holdOriginalSpeed != null
                          ? null
                          : _openSettings,
                      icon: const Icon(
                        Icons.settings_outlined,
                        size: 27,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (session.buffering)
                      const SizedBox.square(
                        dimension: 72,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      ),
                    VideoPlaybackButton(session: session),
                  ],
                ),
              ),
              Positioned(
                left: sideInset,
                right: sideInset,
                bottom: bottomInset,
                child: Row(
                  children: [
                    _VideoControlBackground(
                      child: SizedBox(
                        height: controlHeight,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Center(
                            child: ListenableBuilder(
                              listenable: _progressListenable,
                              builder: (context, _) {
                                final position =
                                    _dragPosition.value?.round() ??
                                    session.positionMs;
                                final durationLabel = session.durationMs > 0
                                    ? videoClock(session.durationMs)
                                    : session.track.duration.isNotEmpty
                                    ? session.track.duration
                                    : '0:00';
                                return Text(
                                  '${videoClock(position)} / $durationLabel',
                                  key: const Key('video-progress-time'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: session.chapters.isEmpty
                            ? const SizedBox.shrink()
                            : _VideoControlBackground(
                                child: InkWell(
                                  key: const Key('video-chapters'),
                                  onTap: _openChapters,
                                  child: SizedBox(
                                    height: controlHeight,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: ListenableBuilder(
                                              listenable: _progressListenable,
                                              builder: (context, _) {
                                                final posMs =
                                                    _dragPosition.value
                                                        ?.round() ??
                                                    session.positionMs;
                                                final chapter = session
                                                    .chapterAt(posMs);
                                                return Text(
                                                  chapter?.title ?? '챕터',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12.5,
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_right_rounded,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _VideoControlBackground(
                      child: IconButton(
                        key: const Key('video-fullscreen'),
                        tooltip: widget.fullscreen ? '전체화면 닫기' : '전체화면',
                        onPressed: () => _navigate(widget.onFullscreen),
                        padding: EdgeInsets.zero,
                        constraints: BoxConstraints.tightFor(
                          width: controlHeight,
                          height: controlHeight,
                        ),
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(
                          widget.fullscreen
                              ? Icons.fullscreen_exit_rounded
                              : Icons.fullscreen_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            ValueListenableBuilder<double?>(
              valueListenable: _dragPosition,
              builder: (context, dragMs, _) {
                if (dragMs == null || session.durationMs <= 0) {
                  return const SizedBox.shrink();
                }
                final posMs = dragMs.round().clamp(0, session.durationMs);
                final fraction = (posMs / session.durationMs).clamp(0.0, 1.0);
                final frame = session.storyboard?.frameAt(
                  posMs,
                  durationMs: session.durationMs,
                );
                final chapter = session.chapterAt(posMs);
                final previewBottom = widget.fullscreen
                    ? fullscreenControlsBottom + controlHeight + 12
                    : bottomInset + controlHeight + 12;
                return Positioned(
                  left: sideInset,
                  right: sideInset,
                  bottom: previewBottom,
                  child: IgnorePointer(
                    child: _SeekPreviewOverlay(
                      key: const Key('video-seek-preview'),
                      fraction: fraction,
                      positionMs: posMs,
                      chapterTitle: chapter?.title,
                      frame: frame,
                    ),
                  ),
                );
              },
            ),
            if (_seekDirection != 0 && _seekAccumulatedSeconds > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: Align(
                    alignment: Alignment(_seekDirection < 0 ? -0.58 : 0.58, 0),
                    child: KeyedSubtree(
                      key: const Key('video-seek-feedback'),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_seekDirection < 0) ...[
                            const Icon(
                              Icons.chevron_left_rounded,
                              color: Colors.white,
                              size: 36,
                              shadows: [
                                Shadow(color: Colors.black54, blurRadius: 8),
                              ],
                            ),
                            const SizedBox(width: 22),
                            Text(
                              '-$_seekAccumulatedSeconds',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                shadows: [
                                  Shadow(color: Colors.black54, blurRadius: 8),
                                ],
                              ),
                            ),
                          ] else ...[
                            Text(
                              '+$_seekAccumulatedSeconds',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                shadows: [
                                  Shadow(color: Colors.black54, blurRadius: 8),
                                ],
                              ),
                            ),
                            const SizedBox(width: 22),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                              size: 36,
                              shadows: [
                                Shadow(color: Colors.black54, blurRadius: 8),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (_holdOriginalSpeed != null)
              Positioned(
                key: const Key('video-hold-speed-indicator'),
                top: widget.fullscreen ? fullscreenTopInset : 12,
                left: 0,
                right: 0,
                child: const IgnorePointer(
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.all(Radius.circular(18)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        child: Text(
                          '2배속',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (session.playbackError != null)
              Positioned(
                left: 12,
                right: 12,
                top: 52,
                child: IgnorePointer(
                  child: Text(
                    session.playbackError!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      backgroundColor: Colors.black87,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
      final animatedPlayer = AnimatedBuilder(
        animation: _fsDragController,
        child: player,
        builder: (context, cachedPlayer) {
          final t = _fsDragController.value;
          if (!widget.fullscreen) {
            final scale = 1.0 + t * 0.12;
            return Transform.translate(
              offset: Offset(0, -14 * t),
              child: Transform.scale(scale: scale, child: cachedPlayer),
            );
          }
          final scale = 1.0 - t * 0.16;
          return ColoredBox(
            color: Colors.black.withValues(
              alpha: (1.0 - t * 0.65).clamp(0.0, 1.0),
            ),
            child: Transform.translate(
              offset: Offset(0, 72 * t),
              child: Transform.scale(
                scale: scale,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18 * t),
                  child: cachedPlayer,
                ),
              ),
            ),
          );
        },
      );
      return widget.layoutBuilder?.call(animatedPlayer, seekBar) ??
          Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              animatedPlayer,
              if (!widget.fullscreen || showControls)
                Positioned(
                  left: widget.fullscreen ? sideInset : 0,
                  right: widget.fullscreen ? sideInset : 0,
                  bottom: widget.fullscreen ? fullscreenSeekBarBottom : 0,
                  child: seekBar,
                ),
            ],
          );
    },
  );
}

class _VideoControlBackground extends StatelessWidget {
  const _VideoControlBackground({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withValues(alpha: .41),
    borderRadius: BorderRadius.circular(999),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _VideoSeekTrackShape extends SliderTrackShape {
  const _VideoSeekTrackShape({this.chapterFractions = const []});

  final List<double> chapterFractions;

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final trackHeight = sliderTheme.trackHeight ?? 2.5;
    return Rect.fromLTWH(
      offset.dx,
      offset.dy + (parentBox.size.height - trackHeight) / 2,
      parentBox.size.width,
      trackHeight,
    );
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
  }) {
    final trackRect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    if (trackRect.width <= 0 || trackRect.height <= 0) return;

    final canvas = context.canvas;
    final inactivePaint = Paint()
      ..color = sliderTheme.inactiveTrackColor ?? Colors.white30;
    final bufferedPaint = Paint()
      ..color = sliderTheme.secondaryActiveTrackColor ?? Colors.white54;
    final activePaint = Paint()
      ..color = sliderTheme.activeTrackColor ?? const Color(0xFFFF0035);

    final activeX = thumbCenter.dx.clamp(trackRect.left, trackRect.right);
    final bufferedX = (secondaryOffset?.dx ?? trackRect.left).clamp(
      trackRect.left,
      trackRect.right,
    );

    final cuts = <double>[0.0];
    if (chapterFractions.isNotEmpty) {
      final sorted = [...chapterFractions]..sort();
      for (final f in sorted) {
        if (f > cuts.last + 0.005 && f < 0.995) cuts.add(f);
      }
    }
    cuts.add(1.0);

    const gapHalf = 1.4;
    final radius = Radius.circular(trackRect.height / 2);

    for (var i = 0; i < cuts.length - 1; i++) {
      final rawLeft = trackRect.left + trackRect.width * cuts[i];
      final rawRight = trackRect.left + trackRect.width * cuts[i + 1];
      final segLeft = i == 0 ? rawLeft : rawLeft + gapHalf;
      final segRight = i == cuts.length - 2 ? rawRight : rawRight - gapHalf;
      if (segRight <= segLeft) continue;

      final segRect = Rect.fromLTRB(
        segLeft,
        trackRect.top,
        segRight,
        trackRect.bottom,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(segRect, radius), inactivePaint);

      if (bufferedX > segLeft) {
        final bRight = bufferedX.clamp(segLeft, segRight);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(segLeft, trackRect.top, bRight, trackRect.bottom),
            radius,
          ),
          bufferedPaint,
        );
      }

      if (activeX > segLeft) {
        final aRight = activeX.clamp(segLeft, segRight);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(segLeft, trackRect.top, aRight, trackRect.bottom),
            radius,
          ),
          activePaint,
        );
      }
    }
  }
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
    listenable: session.controlsChanges,
    builder: (context, _) => PlayerCircleButton(
      tooltip: compact
          ? (session.playing ? 'PiP 일시정지' : 'PiP 재생')
          : (session.playing ? '영상 일시정지' : '영상 재생'),
      onTap: () => unawaited(session.togglePlayback()),
      onMedia: true,
      mediaOpacity: compact ? .205 : .41,
      showBorder: false,
      size: compact ? 32 : 64,
      iconSize: compact ? 19 : 42,
      icon: session.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
    ),
  );
}

class _AutoplayToggle extends StatelessWidget {
  const _AutoplayToggle({required this.session});
  final VideoWatchSession session;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '다음 영상 자동재생',
    toggled: session.autoplay,
    button: true,
    child: Tooltip(
      message: session.autoplay ? '자동재생 켜짐' : '자동재생 꺼짐',
      child: InkWell(
        key: const Key('video-autoplay-toggle'),
        borderRadius: BorderRadius.circular(20),
        onTap: session.toggleAutoplay,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Container(
            width: 42,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.white38,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(2),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 140),
              alignment: session.autoplay
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  session.autoplay
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                  color: Colors.black54,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PlayerSheetCard extends StatelessWidget {
  const _PlayerSheetCard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ReplicaWindowCard(
    maxHeightFactor: 0.75,
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: child,
    ),
  );
}

class _VideoSettingsSheet extends StatefulWidget {
  const _VideoSettingsSheet({required this.session});
  final VideoWatchSession session;
  @override
  State<_VideoSettingsSheet> createState() => _VideoSettingsSheetState();
}

class _VideoSettingsSheetState extends State<_VideoSettingsSheet> {
  String _page = 'settings';

  List<VideoQuality> get _qualities => widget.session.qualities
      .where((option) {
        if (option.id == 'auto' ||
            option.id == 'zero' ||
            option.id == 'highres' ||
            option.id == 'hd2880') {
          return false;
        }
        final height = int.tryParse(
          RegExp(r'\d{3,4}').firstMatch(option.id)?.group(0) ?? '',
        );
        return height == null || height <= 2160;
      })
      .toList(growable: false);

  String _qualityLabel(String id) {
    if (id == 'auto' || id.isEmpty) return '자동';
    if (id == 'auto_resolution') return '자동 (화질)';
    for (final quality in widget.session.qualities) {
      if (quality.id == id) return quality.label;
    }
    return switch (id) {
      'tiny' => '144p',
      'small' => '240p',
      'medium' => '360p',
      'large' => '480p',
      'hd720' => '720p',
      'hd1080' => '1080p',
      'hd1440' => '1440p',
      'hd2160' => '2160p',
      _ => id,
    };
  }

  Widget _choice(
    String title,
    bool selected,
    Future<void> Function() action, {
    String? subtitle,
  }) => ListTile(
    minTileHeight: 48,
    leading: Icon(
      selected
          ? Icons.radio_button_checked_rounded
          : Icons.radio_button_unchecked_rounded,
    ),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    selected: selected,
    onTap: () async {
      await action();
      if (mounted) Navigator.pop(context);
    },
  );

  Widget _navigation(String title, String value, IconData icon, String page) =>
      ListTile(
        minTileHeight: 48,
        leading: Icon(icon),
        title: Text(title),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
        onTap: () => setState(() => _page = page),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session.controlsChanges,
    builder: (context, _) {
      final session = widget.session;
      final actual = _qualityLabel(session.actualQuality);
      final quality = session.quality == 'auto' && actual != '자동'
          ? '자동 ($actual)'
          : session.quality == 'auto_resolution' && actual != '자동'
          ? '자동 (화질 · $actual)'
          : _qualityLabel(session.quality);
      return PopScope(
        canPop: _page == 'settings',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && mounted) setState(() => _page = 'settings');
        },
        child: _PlayerSheetCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_page != 'settings')
                ListTile(
                  leading: IconButton(
                    tooltip: '뒤로',
                    onPressed: () => setState(() => _page = 'settings'),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  title: Text(switch (_page) {
                    'quality' => '화질',
                    'speed' => '재생 속도',
                    _ => '자막',
                  }, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              if (_page == 'settings') ...[
                _navigation('화질', quality, Icons.tune_rounded, 'quality'),
                _navigation(
                  '재생 속도',
                  '${session.speed}x'.replaceFirst('.0x', 'x'),
                  Icons.slow_motion_video_rounded,
                  'speed',
                ),
                _navigation(
                  '자막',
                  session.captionTracks.isEmpty
                      ? '사용 불가'
                      : session.captionsEnabled
                      ? '켜짐'
                      : '꺼짐',
                  Icons.closed_caption_outlined,
                  'captions',
                ),
              ],
              if (_page == 'quality') ...[
                _choice(
                  '자동',
                  session.quality == 'auto',
                  () => session.setQuality('auto'),
                ),
                _choice(
                  '자동 (화질)',
                  session.quality == 'auto_resolution',
                  () => session.setQuality('auto_resolution'),
                ),
                for (final option in _qualities)
                  _choice(
                    option.label,
                    session.quality == option.id,
                    () => session.setQuality(option.id),
                  ),
                if (_qualities.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('선택할 수 있는 추가 화질이 없습니다.'),
                  ),
              ],
              if (_page == 'speed')
                for (final speed in [
                  0.25,
                  0.5,
                  0.75,
                  1.0,
                  1.25,
                  1.5,
                  1.75,
                  2.0,
                ])
                  _choice(
                    speed == 1
                        ? '보통 (1x)'
                        : '${speed}x'.replaceFirst('.0x', 'x'),
                    (session.speed - speed).abs() < 0.001,
                    () => session.setSpeed(speed),
                  ),
              if (_page == 'captions') ...[
                _choice(
                  '사용 안 함',
                  !session.captionsEnabled,
                  () => session.selectCaption(null),
                ),
                for (final track in session.captionTracks)
                  _choice(
                    track.label,
                    session.captionsEnabled &&
                        (session.captionId == track.id ||
                            session.captionId == track.languageCode),
                    () => session.selectCaption(track.id),
                    subtitle: track.automatic ? '자동 생성' : null,
                  ),
                if (session.captionTracks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('이 영상에는 사용할 수 있는 자막이 없습니다.'),
                  ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _SeekPreviewOverlay extends StatelessWidget {
  const _SeekPreviewOverlay({
    super.key,
    required this.fraction,
    required this.positionMs,
    this.chapterTitle,
    this.frame,
  });

  final double fraction;
  final int positionMs;
  final String? chapterTitle;
  final StoryboardFrame? frame;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final previewWidth = frame != null
            ? (maxWidth * 0.36).clamp(112.0, 160.0)
            : 120.0;
        final previewHeight = frame != null
            ? previewWidth * (frame!.height / frame!.width).clamp(0.45, 1.8)
            : 0.0;
        final targetLeft = (fraction * maxWidth) - (previewWidth / 2);
        final clampedLeft = targetLeft.clamp(
          0.0,
          (maxWidth - previewWidth).clamp(0.0, double.infinity),
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            SizedBox(
              width: maxWidth,
              height: previewHeight + (chapterTitle != null ? 42.0 : 24.0),
            ),
            Positioned(
              left: clampedLeft,
              bottom: 0,
              width: previewWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (frame != null) ...[
                    Container(
                      width: previewWidth,
                      height: previewHeight,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.72),
                          width: 1.5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x88000000),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _StoryboardSpriteImage(frame: frame!),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC000000),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      videoClock(positionMs),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (chapterTitle != null && chapterTitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      chapterTitle!,
                      key: const Key('video-seek-preview-chapter'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        shadows: [
                          Shadow(
                            color: Color(0xCC000000),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StoryboardSpriteImage extends StatefulWidget {
  const _StoryboardSpriteImage({required this.frame});

  final StoryboardFrame frame;

  @override
  State<_StoryboardSpriteImage> createState() => _StoryboardSpriteImageState();
}

class _StoryboardSpriteImageState extends State<_StoryboardSpriteImage> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _resolveSheet(widget.frame.sheetUrl);
  }

  @override
  void didUpdateWidget(_StoryboardSpriteImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.frame.sheetUrl != widget.frame.sheetUrl) {
      _resolveSheet(widget.frame.sheetUrl);
    }
  }

  void _resolveSheet(String url) {
    _unsubscribe();
    final stream = NetworkImage(url).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener((info, _) {
      if (!mounted) return;
      setState(() => _image = info.image);
    }, onError: (_, _) {});
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _unsubscribe() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) {
      return const ColoredBox(color: Color(0xFF1A1A1A));
    }
    return CustomPaint(
      painter: _StoryboardSpritePainter(
        image: image,
        sourceRect: widget.frame.sourceRect,
      ),
    );
  }
}

class _StoryboardSpritePainter extends CustomPainter {
  const _StoryboardSpritePainter({
    required this.image,
    required this.sourceRect,
  });

  final ui.Image image;
  final Rect sourceRect;

  @override
  void paint(Canvas canvas, Size size) {
    final clampedSrc = Rect.fromLTWH(
      sourceRect.left.clamp(0.0, image.width.toDouble()),
      sourceRect.top.clamp(0.0, image.height.toDouble()),
      sourceRect.width.clamp(0.0, image.width - sourceRect.left),
      sourceRect.height.clamp(0.0, image.height - sourceRect.top),
    );
    if (clampedSrc.width <= 0 || clampedSrc.height <= 0) return;
    canvas.drawImageRect(
      image,
      clampedSrc,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_StoryboardSpritePainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.sourceRect != sourceRect;
}

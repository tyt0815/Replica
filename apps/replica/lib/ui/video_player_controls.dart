import 'dart:async';

import 'package:flutter/material.dart';

import '../models/video_watch_models.dart';
import 'player_circle_button.dart';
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
    this.layoutBuilder,
  });

  final VideoWatchSession session;
  final Widget surface;
  final VoidCallback onFullscreen;
  final VoidCallback onSwipeDown;
  final bool fullscreen;
  final VoidCallback? onMinimize;
  final Widget Function(Widget player, Widget seekBar)? layoutBuilder;

  @override
  State<VideoPlayerViewport> createState() => _VideoPlayerViewportState();
}

class _VideoPlayerViewportState extends State<VideoPlayerViewport> {
  bool _controlsVisible = false;
  bool _sheetOpen = false;
  double _verticalDrag = 0;
  double? _dragPosition;
  double _doubleTapX = 0;
  bool _wasPlaying = false;
  String? _seekFeedback;
  double? _holdOriginalSpeed;
  Timer? _hideTimer;
  Timer? _feedbackTimer;

  @override
  void initState() {
    super.initState();
    _wasPlaying = widget.session.playing;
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
      _dragPosition = null;
      _seekFeedback = null;
      _hideTimer?.cancel();
      _feedbackTimer?.cancel();
      _armHideTimer();
    }
    if (oldWidget.fullscreen != widget.fullscreen) {
      _restoreHoldSpeed(notify: false);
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
        _dragPosition != null ||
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

  void _seekBy(int milliseconds) {
    final session = widget.session;
    if (!session.seekable) return;
    unawaited(session.seekTo(session.positionMs + milliseconds));
    setState(() => _seekFeedback = milliseconds < 0 ? '10초 뒤로' : '10초 앞으로');
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(const Duration(milliseconds: 750), () {
      if (mounted) setState(() => _seekFeedback = null);
    });
    _armHideTimer();
  }

  void _endVerticalDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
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
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 416),
      builder: (_) => _VideoSettingsSheet(session: widget.session),
    );
    if (!mounted) return;
    _sheetOpen = false;
    _armHideTimer();
  }

  Future<void> _openChapters() async {
    final session = widget.session;
    if (session.chapters.isEmpty) return;
    _hideTimer?.cancel();
    _sheetOpen = true;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _PlayerSheetCard(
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
                onPressed: () => Navigator.pop(sheetContext),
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
                selected: chapter == session.currentChapter,
                onTap: () {
                  unawaited(session.seekTo(chapter.startMs));
                  Navigator.pop(sheetContext);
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) {
      final session = widget.session;
      final showControls = _controlsVisible && _holdOriginalSpeed == null;
      final sideInset = widget.fullscreen ? 36.0 : 12.0;
      final bottomInset = widget.fullscreen ? 48.0 : 8.0;
      final maxPosition = session.durationMs > 0
          ? session.durationMs.toDouble()
          : 1.0;
      final position = (_dragPosition ?? session.positionMs.toDouble()).clamp(
        0.0,
        maxPosition,
      );
      final durationLabel = session.durationMs > 0
          ? videoClock(session.durationMs)
          : session.track.duration.isNotEmpty
          ? session.track.duration
          : '0:00';
      final seekBar = SizedBox(
        height: 30,
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2,
            activeTrackColor: const Color(0xFFFF0035),
            inactiveTrackColor: Colors.white30,
            secondaryActiveTrackColor: Colors.white54,
            thumbColor: const Color(0xFFFF0035),
            overlayColor: const Color(0x33FF0035),
            thumbShape: RoundSliderThumbShape(
              enabledThumbRadius: showControls ? 6 : 0,
              disabledThumbRadius: showControls ? 6 : 0,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            trackShape: const _VideoSeekTrackShape(),
          ),
          child: Slider(
            key: const Key('video-seek-slider'),
            padding: EdgeInsets.zero,
            min: 0,
            max: maxPosition,
            value: position,
            secondaryTrackValue: session.bufferedPositionMs.toDouble().clamp(
              0.0,
              maxPosition,
            ),
            onChangeStart: !session.seekable
                ? null
                : (value) {
                    _hideTimer?.cancel();
                    setState(() => _dragPosition = value);
                  },
            onChanged: !session.seekable
                ? null
                : (value) => setState(() => _dragPosition = value),
            onChangeEnd: !session.seekable
                ? null
                : (value) {
                    setState(() => _dragPosition = null);
                    unawaited(session.seekTo(value.round()));
                    _armHideTimer();
                  },
          ),
        ),
      );
      final player = GestureDetector(
        onVerticalDragStart: (_) => _verticalDrag = 0,
        onVerticalDragUpdate: (details) => _verticalDrag += details.delta.dy,
        onVerticalDragEnd: _endVerticalDrag,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            IgnorePointer(child: widget.surface),
            LayoutBuilder(
              builder: (context, constraints) => Listener(
                onPointerCancel: (_) => _restoreHoldSpeed(),
                child: GestureDetector(
                  key: const Key('video-surface-tap'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleControls,
                  onLongPressStart: _startHoldSpeed,
                  onLongPressEnd: (_) => _restoreHoldSpeed(),
                  onLongPressCancel: _restoreHoldSpeed,
                  onDoubleTapDown: (details) =>
                      _doubleTapX = details.localPosition.dx,
                  onDoubleTap: () => _seekBy(
                    _doubleTapX < constraints.maxWidth / 2 ? -10000 : 10000,
                  ),
                ),
              ),
            ),
            if (showControls)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: widget.fullscreen ? 76 : 68,
                child: const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x99000000),
                          Color(0x11000000),
                          Colors.transparent,
                        ],
                        stops: [0, .45, 1],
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
            if (session.captionsEnabled && session.captionLines.isNotEmpty)
              Positioned(
                left: 12,
                right: 12,
                bottom: showControls ? (widget.fullscreen ? 112 : 70) : 14,
                child: IgnorePointer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final line in session.captionLines)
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
            if (showControls) ...[
              Positioned(
                top: widget.fullscreen ? 12 : 4,
                left: widget.fullscreen ? sideInset : 4,
                right: widget.fullscreen ? sideInset : 4,
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('video-minimize'),
                      tooltip: 'PiP로 내리기',
                      onPressed: () =>
                          _navigate(widget.onMinimize ?? widget.onSwipeDown),
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 30,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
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
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Text(
                          '${videoClock(position.round())} / $durationLabel',
                          key: const Key('video-progress-time'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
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
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 10,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            session.currentChapter?.title ??
                                                '챕터',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                            ),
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
                    const SizedBox(width: 8),
                    _VideoControlBackground(
                      child: IconButton(
                        key: const Key('video-fullscreen'),
                        tooltip: widget.fullscreen ? '전체화면 닫기' : '전체화면',
                        onPressed: () => _navigate(widget.onFullscreen),
                        icon: Icon(
                          widget.fullscreen
                              ? Icons.fullscreen_exit_rounded
                              : Icons.fullscreen_rounded,
                          color: Colors.white,
                          size: 27,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_seekFeedback != null)
              Center(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(
                        _seekFeedback!,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            if (_holdOriginalSpeed != null)
              Positioned(
                key: const Key('video-hold-speed-indicator'),
                top: 12,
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
      return widget.layoutBuilder?.call(player, seekBar) ??
          Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              player,
              Positioned(
                left: widget.fullscreen ? sideInset : 0,
                right: widget.fullscreen ? sideInset : 0,
                bottom: widget.fullscreen ? 21 : 0,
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
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _VideoSeekTrackShape extends RectangularSliderTrackShape {
  const _VideoSeekTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => Rect.fromLTWH(
    offset.dx,
    offset.dy + (parentBox.size.height - 2) / 2,
    parentBox.size.width,
    2,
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
    builder: (context, _) => PlayerCircleButton(
      tooltip: compact
          ? (session.playing ? 'PiP 일시정지' : 'PiP 재생')
          : (session.playing ? '영상 일시정지' : '영상 재생'),
      onTap: () => unawaited(session.togglePlayback()),
      onMedia: true,
      mediaOpacity: .41,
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
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .8,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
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
    listenable: widget.session,
    builder: (context, _) {
      final session = widget.session;
      final actual = _qualityLabel(session.actualQuality);
      final quality = session.quality == 'auto' && actual != '자동'
          ? '자동 ($actual)'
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

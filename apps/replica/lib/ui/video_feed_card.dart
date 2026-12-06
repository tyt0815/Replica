import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'video_network_image.dart';

import '../models/library_models.dart';
import '../models/video_metadata.dart';
import '../theme/replica_theme.dart';

class VideoAppearance extends InheritedWidget {
  const VideoAppearance({
    super.key,
    required this.radius,
    this.watchedPercentsListenable,
    required super.child,
  });

  final double radius;
  final ValueListenable<Map<String, int>>? watchedPercentsListenable;

  static double radiusOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VideoAppearance>()?.radius ??
      5;
  static ValueListenable<Map<String, int>>? watchedPercentsOf(
    BuildContext context,
  ) => context
      .dependOnInheritedWidgetOfExactType<VideoAppearance>()
      ?.watchedPercentsListenable;

  @override
  bool updateShouldNotify(VideoAppearance oldWidget) =>
      radius != oldWidget.radius ||
      watchedPercentsListenable != oldWidget.watchedPercentsListenable;
}

class VideoWatchedProgressBar extends StatefulWidget {
  const VideoWatchedProgressBar({super.key, required this.track, this.barKey});

  final TrackItem track;
  final Key? barKey;

  @override
  State<VideoWatchedProgressBar> createState() =>
      _VideoWatchedProgressBarState();
}

class _VideoWatchedProgressBarState extends State<VideoWatchedProgressBar> {
  ValueListenable<Map<String, int>>? _listenable;
  int? _progress;

  int? _resolveProgress(Map<String, int>? map) {
    final local = map?[widget.track.id];
    return (local != null && local > 0) ? local : widget.track.watchedPercent;
  }

  void _onMapChanged() {
    final next = _resolveProgress(_listenable?.value);
    if (next == _progress || !mounted) return;
    setState(() => _progress = next);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextListenable = VideoAppearance.watchedPercentsOf(context);
    if (!identical(_listenable, nextListenable)) {
      _listenable?.removeListener(_onMapChanged);
      _listenable = nextListenable;
      _listenable?.addListener(_onMapChanged);
    }
    _progress = _resolveProgress(_listenable?.value);
  }

  @override
  void didUpdateWidget(covariant VideoWatchedProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id ||
        oldWidget.track.watchedPercent != widget.track.watchedPercent) {
      _progress = _resolveProgress(_listenable?.value);
    }
  }

  @override
  void dispose() {
    _listenable?.removeListener(_onMapChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    if (progress == null || progress <= 0) return const SizedBox.shrink();
    return LinearProgressIndicator(
      key: widget.barKey,
      value: (progress / 100).clamp(0, 1),
      color: replicaAccentColor,
      backgroundColor: Colors.white24,
      minHeight: 3,
    );
  }
}

class VideoChannelAvatar extends StatelessWidget {
  const VideoChannelAvatar({
    super.key,
    required this.url,
    this.size = 40,
    this.isLive = false,
  });
  final String? url;
  final double size;
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatar = SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: ColoredBox(
          color: theme.colorScheme.surfaceContainer,
          child: url == null || url!.isEmpty
              ? Icon(Icons.person_outline, size: size * 0.48)
              : VideoNetworkImage(
                  url!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.person_outline, size: size * 0.48),
                ),
        ),
      ),
    );
    if (!isLive) return avatar;
    const liveRed = Color(0xFFFF0035);
    final ringSize = size + 4;
    return SizedBox(
      width: ringSize,
      height: ringSize + 6,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Container(
            key: const Key('video-avatar-live-ring'),
            width: ringSize,
            height: ringSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: liveRed, width: 2),
            ),
            child: avatar,
          ),
          Positioned(
            bottom: 0,
            child: Container(
              key: const Key('video-avatar-live-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: liveRed,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: theme.scaffoldBackgroundColor,
                  width: 1.5,
                ),
              ),
              child: const Text(
                '라이브',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: ReplicaFontSize.microBadge,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class VideoFeedCard extends StatelessWidget {
  static final _metadataSeparator = RegExp(r'\s*[·•]\s*');
  static final _subtitleCache =
      <Object, ({List<String> parts, String subtitle})>{};
  static const int _subtitleCacheLimit = 256;

  static ({List<String> parts, String subtitle}) formatSubtitleParts({
    required String artist,
    String? line1,
    String? line2,
    required DateTime now,
  }) {
    final minuteBucket = now.millisecondsSinceEpoch ~/ 60000;
    final key = (artist, line1, line2, minuteBucket);
    final cached = _subtitleCache[key];
    if (cached != null) return cached;
    final artistTrimmed = artist.trim();
    final parts =
        [
              (text: artist, allowBareViews: false),
              if (line1 != null) (text: line1, allowBareViews: true),
              if (line2 != null) (text: line2, allowBareViews: true),
            ]
            .expand(
              (line) => line.text
                  .split(_metadataSeparator)
                  .map(
                    (part) => formatVideoMetadata(
                      part,
                      now: now,
                      viewsPrefix: '▷',
                      allowBareViews:
                          line.allowBareViews && part.trim() != artistTrimmed,
                    ),
                  ),
            )
            .where((part) => part.trim().isNotEmpty)
            .toSet()
            .toList(growable: false);
    final result = (parts: parts, subtitle: parts.join('  '));
    if (_subtitleCache.length >= _subtitleCacheLimit) {
      _subtitleCache.remove(_subtitleCache.keys.first);
    }
    _subtitleCache[key] = result;
    return result;
  }

  const VideoFeedCard({
    super.key,
    required this.track,
    required this.onTap,
    this.onChannelTap,
    this.channelAvatar,
    this.channelAvatarListenable,
    this.line1,
    this.line2,
    this.trailing,
  });

  final TrackItem track;
  final String? channelAvatar;
  final ValueListenable<String?>? channelAvatarListenable;
  final String? line1;
  final String? line2;
  final VoidCallback onTap;
  final VoidCallback? onChannelTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final subtitleStyle = theme.textTheme.bodySmall?.copyWith(
      fontSize: ReplicaFontSize.meta,
      color: theme.colorScheme.onSurfaceVariant,
    );
    final formattedMeta = formatSubtitleParts(
      artist: track.artist,
      line1: line1,
      line2: line2,
      now: now,
    );
    final subtitleParts = formattedMeta.parts;
    final subtitle = formattedMeta.subtitle;
    final isLive =
        track.isLive ||
        (track.duration.isEmpty &&
            ((line2 ?? '').contains('시청 중') ||
                (line2 ?? '').toLowerCase().contains('watching')));
    final avatarUrl = (channelAvatar != null && channelAvatar!.isNotEmpty)
        ? channelAvatar
        : track.channelAvatar;
    Widget buildAvatar(String? url) => VideoChannelAvatar(
      key: ValueKey('video-avatar-${track.id}'),
      url: url,
      size: 36,
      isLive: isLive,
    );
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
                      VideoNetworkImage(
                        track.thumbnail,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            ColoredBox(color: track.coverColor),
                      ),
                    if (isLive)
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: DecoratedBox(
                          key: ValueKey('video-live-badge-${track.id}'),
                          decoration: BoxDecoration(
                            color: const Color(0xEBFF0035),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.sensors_rounded,
                                  color: Colors.white,
                                  size: 15,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  '라이브',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: ReplicaFontSize.badge,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (track.duration.isNotEmpty)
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
                                fontSize: ReplicaFontSize.badge,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: VideoWatchedProgressBar(
                        track: track,
                        barKey: ValueKey('video-progress-${track.id}'),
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
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onChannelTap,
                    child: channelAvatarListenable == null
                        ? buildAvatar(avatarUrl)
                        : ValueListenableBuilder<String?>(
                            valueListenable: channelAvatarListenable!,
                            builder: (_, url, _) =>
                                buildAvatar(url ?? avatarUrl),
                          ),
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
                            fontSize: ReplicaFontSize.sectionTitle,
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

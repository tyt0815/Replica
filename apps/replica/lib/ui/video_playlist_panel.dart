import 'package:flutter/material.dart';

import 'video_network_image.dart';

import '../models/library_models.dart';
import '../models/video_metadata.dart';
import '../models/video_watch_models.dart';
import '../theme/replica_theme.dart';
import 'video_feed_card.dart';

class VideoPlaylistTrackRow extends StatelessWidget {
  const VideoPlaylistTrackRow({
    super.key,
    required this.track,
    required this.onTap,
    this.thumbnailWidth = 148,
    this.radius = 8,
    this.selected = false,
    this.leading,
    this.trailing,
  });

  final TrackItem track;
  final VoidCallback onTap;
  final double thumbnailWidth;
  final double radius;
  final bool selected;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final now = DateTime.now();
    final metaParts =
        [
              if (track.videoLine1 != null) track.videoLine1!,
              if (track.videoLine2 != null) track.videoLine2!,
            ]
            .expand((line) => line.split(RegExp(r'\s*[·•]\s*')))
            .map(
              (part) => formatVideoMetadata(
                part,
                now: now,
                viewsPrefix: '▷',
                allowBareViews: part.trim() != track.artist.trim(),
              ),
            )
            .where(
              (part) =>
                  part.trim().isNotEmpty && part.trim() != track.artist.trim(),
            )
            .toSet()
            .toList(growable: false);
    final meta = metaParts.join('  ');
    final progress = VideoAppearance.watchedPercentOf(context, track);
    return Material(
      color: selected
          ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (leading != null) ...[
                SizedBox(
                  width: 22,
                  height: thumbnailWidth * 9 / 16,
                  child: Center(child: leading),
                ),
                const SizedBox(width: 6),
              ],
              SizedBox(
                width: thumbnailWidth,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (track.thumbnail.isNotEmpty)
                          VideoNetworkImage(
                            track.thumbnail,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                ColoredBox(color: track.coverColor),
                          )
                        else
                          ColoredBox(color: track.coverColor),
                        if (track.isLive || track.duration.isNotEmpty)
                          Positioned(
                            right: 5,
                            bottom: 5,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: track.isLive
                                    ? replicaAccentColor
                                    : Colors.black.withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 2,
                                ),
                                child: Text(
                                  track.isLive ? '라이브' : track.duration,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: ReplicaFontSize.badge,
                                    fontWeight: FontWeight.w600,
                                    height: 1.1,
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
                              key: ValueKey(
                                'playlist-video-progress-${track.id}',
                              ),
                              value: (progress / 100).clamp(0, 1),
                              color: replicaAccentColor,
                              backgroundColor: Colors.white24,
                              minHeight: 3,
                            ),
                          ),
                      ],
                    ),
                  ),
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
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: ReplicaFontSize.body,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    if (track.artist.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: ReplicaFontSize.caption,
                          color: muted,
                        ),
                      ),
                    ],
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: ReplicaFontSize.caption,
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class VideoPlaylistDockBar extends StatelessWidget {
  const VideoPlaylistDockBar({
    super.key,
    required this.queue,
    required this.onOpen,
  });

  final VideoPlaylistQueue queue;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final next = queue.nextTrack;
    final surface = isDark
        ? theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.90)
        : Colors.white.withValues(alpha: 0.90);
    return Material(
      key: const Key('video-playlist-dock'),
      color: surface,
      elevation: 4,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.playlist_play_rounded,
                size: 24,
                color: theme.colorScheme.onSurface,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      next != null ? '다음: ${next.title}' : '재생목록 마지막 영상',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: ReplicaFontSize.action,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${queue.title} · ${queue.positionLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: ReplicaFontSize.caption,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.keyboard_arrow_up_rounded,
                size: 22,
                color: theme.colorScheme.onSurface,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VideoPlaylistPanel extends StatelessWidget {
  const VideoPlaylistPanel({
    super.key,
    required this.queue,
    required this.onClose,
    required this.onSelectIndex,
    required this.onToggleRepeat,
    required this.onToggleShuffle,
    this.scrollController,
  });

  final VideoPlaylistQueue queue;
  final VoidCallback onClose;
  final ValueChanged<int> onSelectIndex;
  final VoidCallback onToggleRepeat;
  final VoidCallback onToggleShuffle;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final radius = VideoAppearance.radiusOf(context);
    return Material(
      key: const Key('video-playlist-panel'),
      color: theme.scaffoldBackgroundColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 12,
            child: Center(
              child: Container(
                width: 34,
                height: 3.5,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 4, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RichText(
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        text: TextSpan(
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: ReplicaFontSize.sheetTitle,
                            fontWeight: FontWeight.w800,
                          ),
                          children: [
                            TextSpan(text: queue.title),
                            TextSpan(
                              text: ' · ${queue.positionLabel}',
                              style: TextStyle(
                                fontSize: ReplicaFontSize.meta,
                                fontWeight: FontWeight.w500,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (queue.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          queue.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: ReplicaFontSize.caption,
                            color: muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('video-playlist-close'),
                  tooltip: '재생목록 닫기',
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: Row(
              children: [
                IconButton(
                  key: const Key('video-playlist-repeat'),
                  tooltip: queue.repeat ? '반복 재생 켜짐' : '반복 재생 꺼짐',
                  onPressed: onToggleRepeat,
                  icon: Icon(
                    Icons.repeat_rounded,
                    color: queue.repeat
                        ? replicaAccentColor
                        : theme.colorScheme.onSurface,
                  ),
                ),
                IconButton(
                  key: const Key('video-playlist-shuffle'),
                  tooltip: queue.shuffle ? '셔플 켜짐' : '셔플 꺼짐',
                  onPressed: onToggleShuffle,
                  icon: Icon(
                    Icons.shuffle_rounded,
                    color: queue.shuffle
                        ? replicaAccentColor
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 0.5,
            color: theme.colorScheme.outlineVariant,
          ),
          Expanded(
            child: ListView.builder(
              key: const Key('video-playlist-items'),
              controller: scrollController,
              padding: EdgeInsets.only(
                top: 4,
                bottom: MediaQuery.viewPaddingOf(context).bottom + 12,
              ),
              itemCount: queue.tracks.length,
              itemBuilder: (context, index) {
                final track = queue.tracks[index];
                final isCurrent = index == queue.currentIndex;
                return VideoPlaylistTrackRow(
                  key: ValueKey('video-playlist-item-${track.id}-$index'),
                  track: track,
                  thumbnailWidth: 128,
                  radius: radius,
                  selected: isCurrent,
                  leading: isCurrent
                      ? const Icon(
                          Icons.play_arrow_rounded,
                          size: 18,
                          color: replicaAccentColor,
                        )
                      : Icon(
                          Icons.drag_handle_rounded,
                          size: 16,
                          color: muted.withValues(alpha: 0.6),
                        ),
                  onTap: () => onSelectIndex(index),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

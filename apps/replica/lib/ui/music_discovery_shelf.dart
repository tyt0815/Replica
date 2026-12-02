import 'package:flutter/material.dart';

import '../core/thumbnail_cache.dart';
import '../models/library_models.dart';
import '../models/music_feed.dart';
import '../theme/replica_theme.dart';
import 'video_feed_card.dart';

class MusicDiscoveryShelf extends StatelessWidget {
  const MusicDiscoveryShelf({
    super.key,
    required this.section,
    required this.onPlaylist,
    this.onPlaylistMenu,
    required this.onSong,
  });

  final MusicFeedSection section;
  final ValueChanged<MusicFeedPlaylist> onPlaylist;
  final void Function(BuildContext anchorContext, MusicFeedPlaylist playlist)?
  onPlaylistMenu;
  final void Function(TrackItem, List<TrackItem>) onSong;

  String _formatCount(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.contains('동영상') || trimmed.contains('개')) return trimmed;
    return '동영상 $trimmed개';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = VideoAppearance.radiusOf(context);
    final decodeHeight = (99 * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(128, 360);
    final queue = [
      for (final entry in section.entries)
        if (entry is MusicFeedSong) entry.track,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (section.title.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 16, 10),
            child: Text(
              section.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: ReplicaFontSize.sectionTitle,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        SizedBox(
          height: 178,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: section.entries.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final entry = section.entries[index];
              final isPlaylist = entry is MusicFeedPlaylist;
              final (id, title, thumbnail, subtitle, onTap) = switch (entry) {
                MusicFeedSong(:final track) => (
                  track.id,
                  track.title,
                  track.thumbnail,
                  track.artist,
                  () => onSong(track, queue),
                ),
                MusicFeedPlaylist() => (
                  entry.id,
                  entry.title,
                  entry.thumbnail,
                  entry.subtitle,
                  () => onPlaylist(entry),
                ),
              };
              final countLabel = entry is MusicFeedPlaylist
                  ? _formatCount(entry.itemCount)
                  : '';
              return SizedBox(
                width: 176,
                child: InkWell(
                  key: ValueKey(
                    'popular-music-${isPlaylist ? 'playlist' : 'song'}-$id',
                  ),
                  borderRadius: BorderRadius.circular(radius),
                  onTap: onTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isPlaylist) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.35),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(radius),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 1.5),
                      ],
                      ClipRRect(
                        borderRadius: BorderRadius.circular(radius),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedCoverImage(
                                imageUrl: thumbnail,
                                decodeHeight: decodeHeight,
                                fit: BoxFit.cover,
                                fallback: ColoredBox(
                                  color:
                                      theme.colorScheme.surfaceContainerHighest,
                                  child: Icon(
                                    isPlaylist
                                        ? Icons.playlist_play_rounded
                                        : Icons.play_circle_outline_rounded,
                                    size: 34,
                                  ),
                                ),
                              ),
                              if (isPlaylist)
                                Positioned(
                                  right: 6,
                                  bottom: 6,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.72,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.playlist_play_rounded,
                                            size: 15,
                                            color: Colors.white,
                                          ),
                                          if (countLabel.isNotEmpty) ...[
                                            const SizedBox(width: 3),
                                            Text(
                                              countLabel,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: ReplicaFontSize.badge,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              else ...[
                                if (entry is MusicFeedSong &&
                                    entry.track.duration.isNotEmpty &&
                                    !entry.track.isLive)
                                  Positioned(
                                    right: 6,
                                    bottom: 6,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black87,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 2,
                                        ),
                                        child: Text(
                                          entry.track.duration,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: ReplicaFontSize.badge,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (entry is MusicFeedSong)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: VideoWatchedProgressBar(
                                      track: entry.track,
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontSize: ReplicaFontSize.body,
                                    fontWeight: FontWeight.w700,
                                    height: 1.22,
                                  ),
                                ),
                                if (subtitle.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontSize: ReplicaFontSize.meta,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (entry is MusicFeedPlaylist &&
                              onPlaylistMenu != null)
                            Builder(
                              builder: (anchorContext) => Tooltip(
                                message: '재생목록 메뉴',
                                child: InkWell(
                                  key: ValueKey(
                                    'popular-music-playlist-menu-${entry.id}',
                                  ),
                                  customBorder: const CircleBorder(),
                                  onTap: () =>
                                      onPlaylistMenu!(anchorContext, entry),
                                  child: SizedBox(
                                    width: 36,
                                    height: 36,
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: Icon(
                                        Icons.more_vert,
                                        size: 22,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../core/thumbnail_cache.dart';
import '../models/library_models.dart';
import '../models/music_feed.dart';

class MusicDiscoveryShelf extends StatelessWidget {
  const MusicDiscoveryShelf({
    super.key,
    required this.section,
    required this.onPlaylist,
    required this.onSong,
  });

  final MusicFeedSection section;
  final ValueChanged<MusicFeedPlaylist> onPlaylist;
  final void Function(TrackItem, List<TrackItem>) onSong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final queue = [
      for (final entry in section.entries)
        if (entry is MusicFeedSong) entry.track,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (section.title.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
            child: Text(
              section.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        SizedBox(
          height: 206,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: section.entries.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final entry = section.entries[index];
              final (
                id,
                title,
                thumbnail,
                subtitle,
                icon,
                onTap,
              ) = switch (entry) {
                MusicFeedSong(:final track) => (
                  track.id,
                  track.title,
                  track.thumbnail,
                  track.artist,
                  Icons.music_note_rounded,
                  () => onSong(track, queue),
                ),
                MusicFeedPlaylist() => (
                  entry.id,
                  entry.title,
                  entry.thumbnail,
                  entry.subtitle,
                  Icons.playlist_play_rounded,
                  () => onPlaylist(entry),
                ),
              };
              return SizedBox(
                width: 128,
                child: InkWell(
                  key: ValueKey(
                    'popular-music-${entry is MusicFeedSong ? 'song' : 'playlist'}-$id',
                  ),
                  borderRadius: BorderRadius.circular(10),
                  onTap: onTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox.square(
                          dimension: 128,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedCoverImage(
                                imageUrl: thumbnail,
                                fit: BoxFit.cover,
                                fallback: ColoredBox(
                                  color:
                                      theme.colorScheme.surfaceContainerHighest,
                                  child: Icon(icon, size: 36),
                                ),
                              ),
                              Positioned(
                                right: 5,
                                bottom: 5,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(3),
                                    child: Icon(
                                      icon,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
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

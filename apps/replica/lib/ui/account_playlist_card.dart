import 'package:flutter/material.dart';

import '../core/thumbnail_cache.dart';
import '../models/account_playlist.dart';

class AccountPlaylistCard extends StatelessWidget {
  const AccountPlaylistCard({
    super.key,
    required this.playlist,
    required this.title,
    required this.radius,
    required this.onTap,
    required this.trailing,
  });

  final AccountPlaylist playlist;
  final String title;
  final double radius;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth * 0.42;
          return InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onTap,
            child: Row(
              children: [
                SizedBox(
                  width: width,
                  child: Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: 8,
                        right: 8,
                        height: 20,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(radius),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        left: 4,
                        right: 4,
                        height: 20,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(radius),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: AspectRatio(
                            key: ValueKey(
                              'account-playlist-thumbnail-${playlist.id}',
                            ),
                            aspectRatio: 16 / 9,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CachedCoverImage(
                                  imageUrl: playlist.thumbnail,
                                  fit: BoxFit.cover,
                                  fallback: ColoredBox(
                                    color:
                                        theme.colorScheme.surfaceContainerHigh,
                                    child: Icon(
                                      Icons.playlist_play_rounded,
                                      color: theme.colorScheme.onSurfaceVariant,
                                      size: 32,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 5,
                                  bottom: 5,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.7,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            playlist.id == 'LL'
                                                ? Icons.thumb_up_outlined
                                                : playlist.id == 'WL'
                                                ? Icons.watch_later_outlined
                                                : Icons.playlist_play_rounded,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                          if (playlist
                                              .itemCount
                                              .isNotEmpty) ...[
                                            const SizedBox(width: 4),
                                            Text(
                                              playlist.itemCount,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      if (playlist.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          playlist.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                trailing,
              ],
            ),
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../core/thumbnail_cache.dart';
import '../models/account_playlist.dart';
import '../theme/replica_theme.dart';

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

  String _formatItemCount(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.contains('동영상') || trimmed.contains('개')) return trimmed;
    return '동영상 $trimmed개';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final countLabel = _formatItemCount(playlist.itemCount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth * 0.44).clamp(144.0, 200.0);
          final decodeHeight =
              ((width * 9 / 16) * MediaQuery.devicePixelRatioOf(context))
                  .round()
                  .clamp(128, 420);
          return InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onTap,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: width,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                      ClipRRect(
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
                                decodeHeight: decodeHeight,
                                fit: BoxFit.cover,
                                fallback: ColoredBox(
                                  color: theme.colorScheme.surfaceContainerHigh,
                                  child: Icon(
                                    Icons.playlist_play_rounded,
                                    color: theme.colorScheme.onSurfaceVariant,
                                    size: 32,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 6,
                                bottom: 6,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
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
                                        Icon(
                                          playlist.id == 'LL'
                                              ? Icons.thumb_up_outlined
                                              : playlist.id == 'WL'
                                              ? Icons.watch_later_outlined
                                              : Icons.playlist_play_rounded,
                                          size: 15,
                                          color: Colors.white,
                                        ),
                                        if (countLabel.isNotEmpty) ...[
                                          const SizedBox(width: 4),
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
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: ReplicaFontSize.body,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        if (playlist.subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            playlist.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: ReplicaFontSize.meta,
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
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

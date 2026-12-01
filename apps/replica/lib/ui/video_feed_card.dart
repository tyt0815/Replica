import 'package:flutter/material.dart';

import '../models/library_models.dart';
import '../models/video_metadata.dart';

class VideoAppearance extends InheritedWidget {
  const VideoAppearance({
    super.key,
    required this.radius,
    required super.child,
  });
  final double radius;
  static double radiusOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VideoAppearance>()?.radius ??
      10;
  @override
  bool updateShouldNotify(VideoAppearance oldWidget) =>
      radius != oldWidget.radius;
}

class VideoChannelAvatar extends StatelessWidget {
  const VideoChannelAvatar({super.key, required this.url, this.size = 40});
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipOval(
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: url == null || url!.isEmpty
            ? Icon(Icons.person_outline, size: size * 0.48)
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(Icons.person_outline, size: size * 0.48),
              ),
      ),
    ),
  );
}

class VideoFeedCard extends StatelessWidget {
  const VideoFeedCard({
    super.key,
    required this.track,
    required this.onTap,
    this.channelAvatar,
    this.line1,
    this.line2,
    this.trailing,
  });

  final TrackItem track;
  final String? channelAvatar;
  final String? line1;
  final String? line2;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final subtitleStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final subtitleParts =
        [
              (text: track.artist, allowBareViews: false),
              if (line1 != null) (text: line1!, allowBareViews: true),
              if (line2 != null) (text: line2!, allowBareViews: true),
            ]
            .expand(
              (line) => line.text
                  .split(RegExp(r'\s*[·•]\s*'))
                  .map(
                    (part) => formatVideoMetadata(
                      part,
                      now: now,
                      viewsPrefix: '▷',
                      allowBareViews:
                          line.allowBareViews &&
                          part.trim() != track.artist.trim(),
                    ),
                  ),
            )
            .where((part) => part.trim().isNotEmpty)
            .toSet()
            .toList(growable: false);
    final subtitle = subtitleParts.join('  ');
    final progress = track.watchedPercent;
    final avatarUrl = (channelAvatar != null && channelAvatar!.isNotEmpty)
        ? channelAvatar
        : track.channelAvatar;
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
                      Image.network(
                        track.thumbnail,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            ColoredBox(color: track.coverColor),
                      ),
                    if (track.duration.isNotEmpty)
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
                                fontSize: 12,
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
                          value: (progress / 100).clamp(0, 1),
                          color: theme.colorScheme.primary,
                          backgroundColor: Colors.white24,
                          minHeight: 3,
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
                  VideoChannelAvatar(
                    key: ValueKey('video-avatar-${track.id}'),
                    url: avatarUrl,
                    size: 36,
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
                            fontSize: 16,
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

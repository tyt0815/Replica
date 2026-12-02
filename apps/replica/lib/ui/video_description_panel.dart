import 'dart:async';

import 'package:flutter/material.dart';

import '../models/video_metadata.dart';
import '../models/video_watch_models.dart';
import '../theme/replica_theme.dart';
import 'video_timestamp_text.dart';
import 'video_watch_session.dart';

class VideoDescriptionPanel extends StatelessWidget {
  const VideoDescriptionPanel({
    super.key,
    required this.session,
    required this.onClose,
    this.scrollController,
  });
  final VideoWatchSession session;
  final VoidCallback onClose;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session.contentChanges,
    builder: (context, _) {
      final theme = Theme.of(context);
      final views =
          session.facts
              .where((fact) => fact.startsWith('조회수'))
              .firstOrNull
              ?.replaceFirst('조회수 ', '') ??
          '—';
      final age =
          session.facts
              .where(
                (fact) => !fact.startsWith('조회수') && !fact.startsWith('좋아요'),
              )
              .lastOrNull ??
          '—';
      final date = session.rawFacts
          .map(
            (fact) =>
                parseVideoPublicationDate('${fact.value} ${fact.label}') ??
                parseVideoPublicationDate(fact.value),
          )
          .whereType<DateTime>()
          .firstOrNull;
      return Material(
        key: const Key('video-description-panel'),
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            _PanelHandle(onClose: onClose),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      session.displayTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: ReplicaFontSize.sheetTitle,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: '설명 닫기',
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  MediaQuery.viewPaddingOf(context).bottom + 24,
                ),
                children: [
                  Row(
                    children: [
                      _DescriptionAvatar(session: session),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          session.displayChannel,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: ReplicaFontSize.body,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    child: Row(
                      children: [
                        _DescriptionMetric(
                          session.displayedLikes ?? '—',
                          '좋아요',
                        ),
                        _DescriptionMetric(views, '조회수'),
                        _DescriptionMetric(
                          date == null ? age : '${date.month}월 ${date.day}일',
                          date == null ? '게시 시기' : '${date.year}년',
                        ),
                      ],
                    ),
                  ),
                  if (session.detailsError != null)
                    TextButton(
                      onPressed: session.loadDetails,
                      child: Text('${session.detailsError} 다시 시도'),
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.brightness == Brightness.dark
                          ? const Color(0xFF202A1B)
                          : const Color(0xFFF0F9E5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: VideoTimestampText(
                        text: session.description ?? '설명을 불러오는 중입니다.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: ReplicaFontSize.bodyCompact,
                          height: 1.35,
                        ),
                        onSeek: (position) =>
                            unawaited(session.seekTo(position)),
                      ),
                    ),
                  ),
                  if (session.chapters.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(
                      '챕터',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: ReplicaFontSize.sectionTitle,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final chapter in session.chapters)
                      ListTile(
                        key: ValueKey('description-chapter-${chapter.startMs}'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.play_circle_outline_rounded),
                        title: Text(chapter.title),
                        subtitle: Text(videoClock(chapter.startMs)),
                        onTap: () => unawaited(session.seekTo(chapter.startMs)),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _PanelHandle extends StatelessWidget {
  const _PanelHandle({required this.onClose});
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 22,
    width: double.infinity,
    child: Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .15),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    ),
  );
}

class _DescriptionMetric extends StatelessWidget {
  const _DescriptionMetric(this.value, this.label);
  final String value, label;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontSize: ReplicaFontSize.sheetTitle,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: ReplicaFontSize.caption,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

class _DescriptionAvatar extends StatelessWidget {
  const _DescriptionAvatar({required this.session});
  final VideoWatchSession session;
  @override
  Widget build(BuildContext context) {
    final decodeSize = (28 * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(48, 128);
    return ClipOval(
      child: SizedBox.square(
        dimension: 28,
        child: session.avatar?.isNotEmpty == true
            ? Image.network(
                session.avatar!,
                cacheWidth: decodeSize,
                cacheHeight: decodeSize,
                filterQuality: FilterQuality.low,
                gaplessPlayback: true,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.person_outline_rounded),
              )
            : const Icon(Icons.person_outline_rounded),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/video_watch_models.dart';
import '../theme/replica_theme.dart';
import 'video_timestamp_text.dart';
import 'video_watch_session.dart';

class VideoCommentsPanel extends StatefulWidget {
  const VideoCommentsPanel({
    super.key,
    required this.session,
    required this.onClose,
    this.scrollController,
  });

  final VideoWatchSession session;
  final VoidCallback onClose;
  final ScrollController? scrollController;

  @override
  State<VideoCommentsPanel> createState() => _VideoCommentsPanelState();
}

class _VideoCommentsPanelState extends State<VideoCommentsPanel> {
  late final ScrollController _scroll;
  late final bool _ownsScroll;
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _rating = <String>{};
  VideoComment? _replyTo;
  String? _replyAuthor;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _ownsScroll = widget.scrollController == null;
    _scroll =
        widget.scrollController ??
        ScrollController(
          initialScrollOffset: widget.session.commentsScrollOffset,
          keepScrollOffset: false,
        );
    _text.text = widget.session.commentDraft;
    _replyTo = widget.session.commentReplyTo;
    _replyAuthor = widget.session.commentReplyAuthor;
    widget.session.contentChanges.addListener(_refresh);
    _scroll.addListener(_maybeLoadMore);
    _text.addListener(_refreshComposer);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_ownsScroll &&
          _scroll.hasClients &&
          widget.session.commentsScrollOffset > 0) {
        _scroll.jumpTo(
          widget.session.commentsScrollOffset.clamp(
            0.0,
            _scroll.position.maxScrollExtent,
          ),
        );
      }
      _maybeLoadMore();
    });
  }

  @override
  void didUpdateWidget(VideoCommentsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.contentChanges.removeListener(_refresh);
      widget.session.contentChanges.addListener(_refresh);
      _replyTo = widget.session.commentReplyTo;
      _replyAuthor = widget.session.commentReplyAuthor;
      _actionError = null;
      _rating.clear();
      _text.text = widget.session.commentDraft;
      if (_scroll.hasClients) {
        _scroll.jumpTo(widget.session.commentsScrollOffset);
      }
    }
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
  }

  void _refreshComposer() {
    widget.session.commentDraft = _text.text;
  }

  void _maybeLoadMore() {
    if (_scroll.hasClients) {
      widget.session.commentsScrollOffset = _scroll.offset;
    }
    if (!mounted ||
        !_scroll.hasClients ||
        !_scroll.position.hasContentDimensions ||
        _scroll.position.extentAfter > 240 ||
        widget.session.loadingComments ||
        widget.session.commentsError != null ||
        widget.session.commentsContinuation == null) {
      return;
    }
    unawaited(widget.session.loadMoreComments());
  }

  @override
  void dispose() {
    widget.session.contentChanges.removeListener(_refresh);
    _scroll.removeListener(_maybeLoadMore);
    if (_ownsScroll) _scroll.dispose();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _beginReply(VideoComment root, {String? author}) {
    if (root.replyToken == null) return;
    setState(() {
      _replyTo = root;
      _replyAuthor = author ?? root.author;
      widget.session.commentReplyTo = _replyTo;
      widget.session.commentReplyAuthor = _replyAuthor;
      _actionError = null;
    });
    if (author != null && author.isNotEmpty && _text.text.trim().isEmpty) {
      _text.text = '${author.startsWith('@') ? author : '@$author'} ';
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
    }
    _focus.requestFocus();
  }

  Future<void> _send() async {
    final session = widget.session;
    final text = _text.text.trim();
    if (text.isEmpty || widget.session.sendingComment) return;
    setState(() => _actionError = null);
    try {
      await session.sendComment(text, replyTo: _replyTo);
      if (!mounted || session != widget.session) return;
      _text.clear();
      setState(() {
        _replyTo = null;
        _replyAuthor = null;
        session.commentReplyTo = null;
        session.commentReplyAuthor = null;
      });
      _focus.unfocus();
    } catch (_) {
      if (mounted && session == widget.session) {
        setState(() => _actionError = '댓글을 게시하지 못했습니다. 다시 시도해 주세요.');
      }
    }
  }

  Future<void> _rate(VideoComment comment, bool like) async {
    final session = widget.session;
    if (!_rating.add(comment.id)) return;
    setState(() => _actionError = null);
    try {
      await session.rateComment(comment, like);
    } catch (_) {
      if (mounted && session == widget.session) {
        setState(() => _actionError = '댓글 반응을 변경하지 못했습니다. 다시 시도해 주세요.');
      }
    } finally {
      _rating.remove(comment.id);
      if (mounted) setState(() {});
    }
  }

  String _sortTitle(String title) {
    final value = title.toLowerCase();
    if (value.contains('newest') || value.contains('최신')) return '최신순';
    if (value.contains('top') || value.contains('인기')) return '인기순';
    return title;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = widget.session;
    return Material(
      key: const Key('video-comments-panel'),
      color: theme.scaffoldBackgroundColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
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
          SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.only(left: 14, right: 4),
              child: Row(
                children: [
                  Text(
                    '댓글',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: ReplicaFontSize.sectionTitle,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (session.commentsCount case final count?) ...[
                    const SizedBox(width: 6),
                    Text(
                      count,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: ReplicaFontSize.meta,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: session.commentSort.isEmpty
                        ? const SizedBox.shrink()
                        : Align(
                            alignment: Alignment.centerRight,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (
                                    var index = 0;
                                    index < session.commentSort.length;
                                    index++
                                  ) ...[
                                    if (index > 0) const SizedBox(width: 6),
                                    () {
                                      final sort = session.commentSort[index];
                                      final selected =
                                          session.selectedCommentSort == null
                                          ? sort.selected
                                          : session.selectedCommentSort ==
                                                sort.token;
                                      return ChoiceChip(
                                        key: ValueKey(
                                          'video-comment-sort-$index',
                                        ),
                                        label: Text(_sortTitle(sort.title)),
                                        selected: selected,
                                        showCheckmark: false,
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        labelPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 3,
                                            ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 0,
                                        ),
                                        side: BorderSide.none,
                                        selectedColor:
                                            theme.colorScheme.onSurface,
                                        backgroundColor:
                                            theme.colorScheme.surfaceContainer,
                                        labelStyle: TextStyle(
                                          fontSize: ReplicaFontSize.caption,
                                          color: selected
                                              ? theme.colorScheme.surface
                                              : theme.colorScheme.onSurface,
                                        ),
                                        onSelected: session.loadingComments
                                            ? null
                                            : (_) {
                                                if (selected) return;
                                                _focus.unfocus();
                                                setState(() {
                                                  _replyTo = null;
                                                  _replyAuthor = null;
                                                  _actionError = null;
                                                });
                                                unawaited(
                                                  session.loadMoreComments(
                                                    sortToken: sort.token,
                                                  ),
                                                );
                                                if (_scroll.hasClients) {
                                                  _scroll.jumpTo(0);
                                                }
                                              },
                                      );
                                    }(),
                                  ],
                                ],
                              ),
                            ),
                          ),
                  ),
                  IconButton(
                    key: const Key('video-comments-close'),
                    tooltip: '댓글 닫기',
                    visualDensity: VisualDensity.compact,
                    iconSize: 20,
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          ),
          Divider(
            height: 1,
            thickness: 0.5,
            color: theme.colorScheme.outlineVariant,
          ),
          Expanded(
            child: ListView.builder(
              key: const Key('video-comments-list'),
              controller: _scroll,
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: session.comments.length + 1,
              itemBuilder: (context, index) {
                if (index == session.comments.length) return _footer();
                final comment = session.comments[index];
                final thread = session.replies[comment.id];
                final hasReplyToggle =
                    comment.repliesContinuation != null ||
                    comment.replyCount.isNotEmpty ||
                    thread != null;
                final expanded = thread?.expanded == true;
                final groups = expanded
                    ? _groupReplies(comment, thread!.comments)
                    : const <
                        ({VideoComment reply, List<VideoComment> children})
                      >[];
                final hasLoadMoreOrError =
                    expanded &&
                    (thread!.error != null ||
                        (thread.continuation != null && !thread.loading));
                final hasChildren = hasReplyToggle || expanded;
                final treeColor = Color.alphaBlend(
                  theme.colorScheme.onSurface.withValues(alpha: 0.16),
                  theme.scaffoldBackgroundColor,
                );
                return Column(
                  key: ValueKey('video-comment-${comment.id}'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CommentTreeNode(
                      color: treeColor,
                      stemX: hasChildren ? _rootStemX : null,
                      stemStartY: 36,
                      child: _commentRow(comment, root: comment),
                    ),
                    if (!expanded && hasReplyToggle)
                      _CommentTreeNode(
                        color: treeColor,
                        branchX: _rootStemX,
                        branchEndX: _depth1ContentLeft - 4,
                        branchY: 18,
                        continueBranch: false,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            left: _depth1ContentLeft,
                            right: 12,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _replyToggleButton(
                              comment: comment,
                              expanded: false,
                            ),
                          ),
                        ),
                      ),
                    if (expanded) ...[
                      for (var i = 0; i < groups.length; i++) ...[
                        () {
                          final group = groups[i];
                          final hasFollowingDepth1 =
                              i < groups.length - 1 ||
                              thread!.loading ||
                              hasLoadMoreOrError ||
                              hasReplyToggle;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _CommentTreeNode(
                                color: treeColor,
                                branchX: _rootStemX,
                                branchEndX: _depth1ContentLeft - 4,
                                branchY: 16,
                                continueBranch: hasFollowingDepth1,
                                stemX: group.children.isNotEmpty
                                    ? _depth1StemX
                                    : null,
                                stemStartY: 30,
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    left: _depth1ContentLeft - 12,
                                  ),
                                  child: _commentRow(
                                    group.reply,
                                    root: comment,
                                    isReply: true,
                                  ),
                                ),
                              ),
                              for (var j = 0; j < group.children.length; j++)
                                _CommentTreeNode(
                                  color: treeColor,
                                  passThroughXs: hasFollowingDepth1
                                      ? const [_rootStemX]
                                      : const [],
                                  branchX: _depth1StemX,
                                  branchEndX: _depth2ContentLeft - 4,
                                  branchY: 16,
                                  continueBranch: j < group.children.length - 1,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      left: _depth2ContentLeft - 12,
                                    ),
                                    child: _commentRow(
                                      group.children[j],
                                      root: comment,
                                      isReply: true,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        }(),
                      ],
                      if (thread!.loading)
                        _CommentTreeNode(
                          color: treeColor,
                          branchX: _rootStemX,
                          branchEndX: _depth1ContentLeft - 4,
                          branchY: 18,
                          continueBranch: hasLoadMoreOrError || hasReplyToggle,
                          child: const Padding(
                            padding: EdgeInsets.fromLTRB(
                              _depth1ContentLeft,
                              8,
                              12,
                              8,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (hasLoadMoreOrError)
                        _CommentTreeNode(
                          color: treeColor,
                          branchX: _rootStemX,
                          branchEndX: _depth1ContentLeft - 4,
                          branchY: 18,
                          continueBranch: hasReplyToggle,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              left: _depth1ContentLeft,
                              right: 12,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  minimumSize: const Size(0, 36),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () =>
                                    unawaited(session.loadReplies(comment)),
                                child: Text(
                                  thread.error != null
                                      ? '답글을 불러오지 못했습니다. 다시 시도'
                                      : '답글 더보기',
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (hasReplyToggle)
                        _CommentTreeNode(
                          color: treeColor,
                          branchX: _rootStemX,
                          branchEndX: _depth1ContentLeft - 4,
                          branchY: 18,
                          continueBranch: false,
                          child: Padding(
                            padding: const EdgeInsets.only(
                              left: _depth1ContentLeft,
                              right: 12,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _replyToggleButton(
                                comment: comment,
                                expanded: true,
                              ),
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 10),
                  ],
                );
              },
            ),
          ),
          if (_actionError case final error?)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(
                error,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          _composer(),
        ],
      ),
    );
  }

  static const double _rootStemX = 25;
  static const double _depth1ContentLeft = 44;
  static const double _depth1StemX = 54;
  static const double _depth2ContentLeft = 72;

  Widget _replyToggleButton({
    required VideoComment comment,
    required bool expanded,
  }) => TextButton.icon(
    key: ValueKey('video-comment-replies-${comment.id}'),
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      minimumSize: const Size(0, 36),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    onPressed: () => widget.session.toggleReplies(comment),
    icon: Icon(
      expanded
          ? Icons.keyboard_arrow_up_rounded
          : Icons.keyboard_arrow_down_rounded,
      size: 20,
    ),
    label: Text(expanded ? '답글 숨기기' : _replyCountLabel(comment.replyCount)),
  );

  String _normalizeHandle(String? value) {
    if (value == null) return '';
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    return (trimmed.startsWith('@') ? trimmed.substring(1) : trimmed)
        .toLowerCase();
  }

  List<({VideoComment reply, List<VideoComment> children})> _groupReplies(
    VideoComment root,
    List<VideoComment> replies,
  ) {
    final rootHandle = _normalizeHandle(root.author);
    final groups = <({VideoComment reply, List<VideoComment> children})>[];
    final mentionPattern = RegExp(r'^@([^\s]+)');
    for (final reply in replies) {
      final match = mentionPattern.firstMatch(reply.text.trimLeft());
      final mentioned = match != null ? _normalizeHandle(match.group(1)) : '';
      ({VideoComment reply, List<VideoComment> children})? parent;
      if (mentioned.isNotEmpty && mentioned != rootHandle) {
        for (var i = groups.length - 1; i >= 0; i--) {
          if (_normalizeHandle(groups[i].reply.author) == mentioned) {
            parent = groups[i];
            break;
          }
        }
      }
      if (parent != null) {
        parent.children.add(reply);
      } else {
        groups.add((reply: reply, children: <VideoComment>[]));
      }
    }
    return groups;
  }

  String _replyCountLabel(String count) {
    if (count.isEmpty) return '답글 보기';
    if (RegExp(r'^\d[\d,.]*$').hasMatch(count)) return '답글 $count개';
    if (count.contains('답글')) return count;
    return '답글 $count';
  }

  Widget _footer() {
    final session = widget.session;
    if (session.loadingComments) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (session.commentsError != null) {
      return Center(
        child: TextButton(
          onPressed: () => unawaited(session.loadMoreComments()),
          child: const Text('댓글을 불러오지 못했습니다. 다시 시도'),
        ),
      );
    }
    if (session.comments.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('표시할 댓글이 없습니다.')),
      );
    }
    return const SizedBox(height: 12);
  }

  Widget _avatar(VideoComment comment, double size) {
    final decodeSize = (size * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(48, 160);
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: ClipOval(
        child: comment.avatar?.isNotEmpty == true
            ? Image.network(
                comment.avatar!,
                width: size,
                height: size,
                cacheWidth: decodeSize,
                cacheHeight: decodeSize,
                filterQuality: FilterQuality.low,
                gaplessPlayback: true,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(Icons.person_outline_rounded, size: size * 0.65),
              )
            : Icon(Icons.person_outline_rounded, size: size * 0.65),
      ),
    );
  }

  Widget _commentRow(
    VideoComment comment, {
    required VideoComment root,
    bool isReply = false,
  }) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final busy = _rating.contains(comment.id);
    final canLike =
        !busy &&
        (comment.liked ? comment.unlikeToken : comment.likeToken) != null;
    final canDislike =
        !busy &&
        (comment.disliked ? comment.undislikeToken : comment.dislikeToken) !=
            null;
    final likes = comment.liked && comment.likesLiked.isNotEmpty
        ? comment.likesLiked
        : comment.likes;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: _avatar(comment, isReply ? 20 : 26),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (comment.pinned)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      children: [
                        Icon(Icons.push_pin_rounded, size: 12, color: muted),
                        const SizedBox(width: 4),
                        Text(
                          '작성자가 고정함',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: comment.byCreator
                                  ? theme.colorScheme.onSurface
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: comment.byCreator ? 5 : 0,
                                vertical: 1,
                              ),
                              child: Text(
                                comment.author ?? '사용자',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: ReplicaFontSize.caption,
                                  color: comment.byCreator
                                      ? theme.colorScheme.surface
                                      : muted,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          if (comment.verified)
                            Icon(
                              Icons.check_circle_rounded,
                              size: 11,
                              color: muted,
                            ),
                          if (comment.published.isNotEmpty)
                            Text(
                              '· ${comment.published}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: ReplicaFontSize.caption,
                                color: muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox.square(
                      dimension: 24,
                      child: PopupMenuButton<String>(
                        tooltip: '댓글 메뉴',
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.more_horiz_rounded, size: 17),
                        onSelected: (value) {
                          if (value == 'copy') {
                            unawaited(
                              Clipboard.setData(
                                ClipboardData(text: comment.text),
                              ),
                            );
                          }
                          if (value == 'reply') {
                            _beginReply(
                              root,
                              author: isReply ? comment.author : null,
                            );
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'copy', child: Text('복사')),
                          if (root.replyToken != null)
                            const PopupMenuItem(
                              value: 'reply',
                              child: Text('답글 작성'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                VideoTimestampText(
                  text: comment.text,
                  selectable: false,
                  onSeek: (position) =>
                      unawaited(widget.session.seekTo(position)),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: ReplicaFontSize.bodyCompact,
                    height: 1.32,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _ratingButton(
                      key: ValueKey('video-comment-like-${comment.id}'),
                      tooltip: comment.liked ? '댓글 좋아요 취소' : '댓글 좋아요',
                      icon: comment.liked
                          ? Icons.thumb_up_alt_rounded
                          : Icons.thumb_up_outlined,
                      label: likes,
                      selected: comment.liked,
                      onTap: canLike
                          ? () => unawaited(_rate(comment, true))
                          : null,
                    ),
                    _ratingButton(
                      key: ValueKey('video-comment-dislike-${comment.id}'),
                      tooltip: comment.disliked ? '댓글 싫어요 취소' : '댓글 싫어요',
                      icon: comment.disliked
                          ? Icons.thumb_down_alt_rounded
                          : Icons.thumb_down_outlined,
                      selected: comment.disliked,
                      onTap: canDislike
                          ? () => unawaited(_rate(comment, false))
                          : null,
                    ),
                    IconButton(
                      tooltip: '답글 작성',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 28,
                        height: 28,
                      ),
                      visualDensity: VisualDensity.compact,
                      iconSize: 16,
                      onPressed: root.replyToken == null
                          ? null
                          : () => _beginReply(
                              root,
                              author: isReply ? comment.author : null,
                            ),
                      icon: const Icon(Icons.chat_bubble_outline_rounded),
                    ),
                    if (comment.hearted)
                      Icon(
                        Icons.favorite_rounded,
                        color: theme.colorScheme.primary,
                        size: 14,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ratingButton({
    required Key key,
    required String tooltip,
    required IconData icon,
    String label = '',
    bool selected = false,
    required VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        key: key,
        onPressed: onTap,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          minimumSize: const Size(26, 28),
          foregroundColor: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurface,
          disabledForegroundColor: theme.colorScheme.onSurfaceVariant,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(icon, size: 16),
        label: label.isEmpty
            ? const SizedBox.shrink()
            : Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: ReplicaFontSize.caption,
                ),
              ),
      ),
    );
  }

  Widget _composer() {
    final session = widget.session;
    final theme = Theme.of(context);
    final enabled =
        (_replyTo?.replyToken ?? session.createCommentToken) != null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_replyTo != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_replyAuthor ?? '사용자'}님에게 답글',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '답글 작성 취소',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    onPressed: () => setState(() {
                      _replyTo = null;
                      _replyAuthor = null;
                      session.commentReplyTo = null;
                      session.commentReplyAuthor = null;
                    }),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('video-comment-composer'),
                    controller: _text,
                    focusNode: _focus,
                    enabled: enabled && !session.sendingComment,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: enabled
                          ? session.composerPlaceholder
                          : '댓글을 작성할 수 없습니다.',
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainer,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                session.sendingComment
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _text,
                        builder: (_, value, _) => IconButton(
                          key: const Key('video-comment-send'),
                          tooltip: '댓글 게시',
                          onPressed: enabled && value.text.trim().isNotEmpty
                              ? () => unawaited(_send())
                              : null,
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentTreeNode extends StatelessWidget {
  const _CommentTreeNode({
    required this.color,
    required this.child,
    this.passThroughXs = const [],
    this.branchX,
    this.branchEndX,
    this.branchY = 16,
    this.continueBranch = false,
    this.stemX,
    this.stemStartY = 30,
  });

  final Color color;
  final Widget child;
  final List<double> passThroughXs;
  final double? branchX;
  final double? branchEndX;
  final double branchY;
  final bool continueBranch;
  final double? stemX;
  final double stemStartY;

  @override
  Widget build(BuildContext context) {
    if (stemX == null && branchX == null && passThroughXs.isEmpty) {
      return child;
    }
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned(
          top: 0,
          bottom: 0,
          left: 0,
          width: _VideoCommentsPanelState._depth2ContentLeft,
          child: CustomPaint(
            painter: _CommentTreePainter(
              color: color,
              passThroughXs: passThroughXs,
              branchX: branchX,
              branchEndX: branchEndX,
              branchY: branchY,
              continueBranch: continueBranch,
              stemX: stemX,
              stemStartY: stemStartY,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _CommentTreePainter extends CustomPainter {
  const _CommentTreePainter({
    required this.color,
    required this.passThroughXs,
    required this.branchX,
    required this.branchEndX,
    required this.branchY,
    required this.continueBranch,
    required this.stemX,
    required this.stemStartY,
  });

  final Color color;
  final List<double> passThroughXs;
  final double? branchX;
  final double? branchEndX;
  final double branchY;
  final bool continueBranch;
  final double? stemX;
  final double stemStartY;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size, doAntiAlias: false);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.25
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt;

    for (final x in passThroughXs) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    if (branchX case final x?) {
      final endX = branchEndX ?? (x + 14);
      final radius = ((endX - x) * 0.72).clamp(6.0, 12.0);
      final curveTop = (branchY - radius).clamp(0.0, size.height);
      if (continueBranch) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      } else if (curveTop > 0) {
        canvas.drawLine(Offset(x, 0), Offset(x, curveTop), paint);
      }
      final path = Path()
        ..moveTo(x, curveTop)
        ..quadraticBezierTo(x, branchY, x + radius, branchY);
      if (endX > x + radius) {
        path.lineTo(endX, branchY);
      }
      canvas.drawPath(path, paint);
    }

    if (stemX case final sx?) {
      if (size.height > stemStartY) {
        canvas.drawLine(Offset(sx, stemStartY), Offset(sx, size.height), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CommentTreePainter old) =>
      color != old.color ||
      branchX != old.branchX ||
      branchEndX != old.branchEndX ||
      branchY != old.branchY ||
      continueBranch != old.continueBranch ||
      stemX != old.stemX ||
      stemStartY != old.stemStartY ||
      passThroughXs.length != old.passThroughXs.length;
}

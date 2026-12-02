import 'library_models.dart';

enum VideoWatchPanel { details, comments, playlist }

class VideoPlaylistQueue {
  const VideoPlaylistQueue({
    required this.id,
    required this.title,
    this.subtitle = '',
    required this.tracks,
    required this.currentIndex,
    this.repeat = false,
    this.shuffle = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final List<TrackItem> tracks;
  final int currentIndex;
  final bool repeat;
  final bool shuffle;

  String get positionLabel =>
      tracks.isEmpty ? '0/0' : '${currentIndex + 1}/${tracks.length}';

  int? get nextIndex {
    if (tracks.isEmpty) return null;
    if (currentIndex + 1 < tracks.length) return currentIndex + 1;
    if (repeat) return 0;
    return null;
  }

  TrackItem? get nextTrack {
    final idx = nextIndex;
    if (idx == null || idx < 0 || idx >= tracks.length) return null;
    return tracks[idx];
  }

  VideoPlaylistQueue copyWith({
    List<TrackItem>? tracks,
    int? currentIndex,
    bool? repeat,
    bool? shuffle,
  }) => VideoPlaylistQueue(
    id: id,
    title: title,
    subtitle: subtitle,
    tracks: tracks ?? this.tracks,
    currentIndex: currentIndex ?? this.currentIndex,
    repeat: repeat ?? this.repeat,
    shuffle: shuffle ?? this.shuffle,
  );
}

class VideoComment {
  const VideoComment({
    required this.id,
    required this.text,
    this.author,
    this.avatar,
    this.published = '',
    this.likes = '',
    this.likesLiked = '',
    this.liked = false,
    this.disliked = false,
    this.pinned = false,
    this.hearted = false,
    this.byCreator = false,
    this.verified = false,
    this.replyCount = '',
    this.repliesContinuation,
    this.replyToken,
    this.likeToken,
    this.unlikeToken,
    this.dislikeToken,
    this.undislikeToken,
    this.deleteToken,
    this.editToken,
  });

  factory VideoComment.fromJson(Map<String, dynamic> json) => VideoComment(
    id: json['id'] as String? ?? '${json['author']}:${json['text']}',
    text: json['text'] as String? ?? '',
    author: json['author'] as String?,
    avatar: json['avatar'] as String?,
    published: json['published'] as String? ?? '',
    likes: json['likes'] as String? ?? '',
    likesLiked: json['likes_liked'] as String? ?? '',
    liked: json['liked'] == true,
    disliked: json['disliked'] == true,
    pinned:
        json['pinned'] == true ||
        (json['pinned'] is String && (json['pinned'] as String).isNotEmpty),
    hearted: json['hearted'] == true,
    byCreator: json['by_creator'] == true,
    verified: json['verified'] == true,
    replyCount: '${json['reply_count'] ?? ''}',
    repliesContinuation: json['replies_continuation'] as String?,
    replyToken: json['reply_token'] as String?,
    likeToken: json['like_token'] as String?,
    unlikeToken: json['unlike_token'] as String?,
    dislikeToken: json['dislike_token'] as String?,
    undislikeToken: json['undislike_token'] as String?,
    deleteToken: json['delete_token'] as String?,
    editToken: json['edit_token'] as String?,
  );

  final String id, text;
  final String? author, avatar;
  final String published, likes, likesLiked, replyCount;
  final bool liked, disliked, pinned, hearted, byCreator, verified;
  final String? repliesContinuation,
      replyToken,
      likeToken,
      unlikeToken,
      dislikeToken,
      undislikeToken,
      deleteToken,
      editToken;

  VideoComment withRating({required bool liked, required bool disliked}) =>
      VideoComment(
        id: id,
        text: text,
        author: author,
        avatar: avatar,
        published: published,
        likes: likes,
        likesLiked: likesLiked,
        liked: liked,
        disliked: disliked,
        pinned: pinned,
        hearted: hearted,
        byCreator: byCreator,
        verified: verified,
        replyCount: replyCount,
        repliesContinuation: repliesContinuation,
        replyToken: replyToken,
        likeToken: likeToken,
        unlikeToken: unlikeToken,
        dislikeToken: dislikeToken,
        undislikeToken: undislikeToken,
        deleteToken: deleteToken,
        editToken: editToken,
      );
}

class VideoReplyThread {
  VideoReplyThread(this.continuation);
  List<VideoComment> comments = [];
  String? continuation;
  bool expanded = false, loading = false, requested = false;
  String? error;
  final seenCursors = <String>{};
}

typedef VideoChapter = ({String title, int startMs});
typedef VideoCommentSort = ({String title, String token, bool selected});
typedef VideoQuality = ({String id, String label});
typedef VideoCaptionTrack = ({
  String id,
  String label,
  String languageCode,
  bool automatic,
});

int? videoTimestampMs(String value) {
  if (!RegExp(r'^\d{1,3}:[0-5]\d(?::[0-5]\d)?$').hasMatch(value)) return null;
  final parts = value.split(':').map(int.parse).toList();
  return parts.fold<int>(0, (total, part) => total * 60 + part) * 1000;
}

final videoTimestampPattern = RegExp(
  r'(?<![\d:])\d{1,3}:[0-5]\d(?::[0-5]\d)?(?![\d:])',
);

String videoClock(int milliseconds) {
  final seconds = milliseconds.clamp(0, 1 << 52) ~/ 1000;
  final minutes = seconds ~/ 60;
  final second = '${seconds % 60}'.padLeft(2, '0');
  if (minutes < 60) return '$minutes:$second';
  final minute = '${minutes % 60}'.padLeft(2, '0');
  return '${minutes ~/ 60}:$minute:$second';
}

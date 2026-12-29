import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/replica_music_core.dart';
import '../core/backend_request_scope.dart';
import '../models/library_models.dart';
import '../models/video_metadata.dart';
import '../models/video_storyboard.dart';
import '../models/video_watch_models.dart';

typedef RelatedVideo = ({TrackItem track, String? line1, String? line2});

class VideoWatchSession extends ChangeNotifier {
  final contentChanges = ChangeNotifier();
  final controlsChanges = ChangeNotifier();
  Object? _lastControlsState;
  final Map<String, dynamic> _playerState = {};

  @override
  void notifyListeners() {
    final state = (
      playing,
      isLive,
      buffering,
      seekable,
      durationMs,
      ended,
      speed,
      quality,
      actualQuality,
      qualities,
      captionsEnabled,
      captionId,
      captionTracks,
      playbackError,
      autoplay,
      chapters,
      currentChapter,
    );
    if (_lastControlsState != state) {
      _lastControlsState = state;
      controlsChanges.notifyListeners();
    }
    super.notifyListeners();
  }

  void _notifyContent() {
    contentChanges.notifyListeners();
    notifyListeners();
  }

  VideoWatchSession(
    this.core,
    this.track, {
    required this.onPlaying,
    this.onEnded,
    this.autoplay = true,
    this.alwaysNotifyEnded = false,
    this.onAutoplayChanged,
    this.preparePlayback,
    this.preferredQuality,
    this.wifiQuality,
    this.mobileQuality,
    this.initialPositionMs,
    this.onProgressChanged,
  });

  final ReplicaMusicCoreBridge core;
  late final _requests = BackendRequestScope(core);
  final TrackItem track;
  final VoidCallback onPlaying;
  final VoidCallback? onEnded;
  final ValueChanged<bool>? onAutoplayChanged;
  final Future<(String?, int?)> Function()? preparePlayback;
  late final Future<(String?, int?)>? playbackSettings = preparePlayback
      ?.call();
  String? preferredQuality;
  String? wifiQuality;
  String? mobileQuality;
  int? initialPositionMs;
  int nativeStartPositionMs = 0;
  final void Function(
    String videoId,
    int positionMs,
    int durationMs,
    bool ended,
    bool flush,
  )?
  onProgressChanged;
  bool _resumeApplied = false;
  int _lastReportedBucket = -1;
  VoidCallback? dismissPanel;
  VideoWatchPanel? activePanel;
  double commentsScrollOffset = 0;
  String commentDraft = '';
  VideoComment? commentReplyTo;
  String? commentReplyAuthor;
  MethodChannel? _player;
  bool _disposed = false;
  bool _endDelivered = false;
  bool playing = false,
      isLive = false,
      autoplay,
      alwaysNotifyEnded,
      buffering = false,
      seekable = false,
      ended = false;
  int positionMs = 0, durationMs = 0, bufferedPositionMs = 0;
  final videoSurface = ValueNotifier<(int?, double)>((null, 16 / 9));
  int? _pendingSeek;
  double speed = 1;
  String quality = 'auto', actualQuality = '';
  List<VideoQuality> qualities = const [];
  bool captionsEnabled = false;
  String? captionId;
  List<VideoCaptionTrack> captionTracks = const [];
  final _captionText = ValueNotifier<List<String>>(const []);
  ValueListenable<List<String>> get captionText => _captionText;
  List<String> get captionLines => _captionText.value;
  String? playbackError, detailsError, commentsError;
  String? title, channelTitle, channelHandle, channelId, subscribers;
  bool? subscribed;
  String? avatar,
      description,
      commentsCount,
      commentsContinuation,
      createCommentToken;
  String composerPlaceholder = '댓글 올리기…';
  String? likeCount, likeCountLiked;
  String rating = 'INDIFFERENT';
  Map<String, String> _rateTokens = const {};
  List<String> facts = const [];
  List<({String value, String label})> rawFacts = const [];
  List<VideoChapter> chapters = const [];
  VideoStoryboard? storyboard;
  List<VideoComment> comments = const [];
  List<VideoCommentSort> commentSort = const [];
  final Map<String, VideoReplyThread> replies = {};
  final Set<String> _commentCursors = {};
  int _commentGeneration = 0;
  List<RelatedVideo> related = const [];
  final Map<String, String> relatedAvatars = {};
  final Map<String, ValueNotifier<String?>> _relatedAvatarNotifiers = {};
  final Set<String> _pendingRelatedAvatars = {};
  bool loadingComments = false,
      updatingSubscription = false,
      updatingRating = false;
  bool sendingComment = false;
  String? selectedCommentSort;

  String? _trackPublishedAge(DateTime now) {
    final sep = RegExp(r'\s*[·•]\s*');
    for (final raw in [track.videoLine1, track.videoLine2]) {
      if (raw == null || raw.isEmpty) continue;
      for (final part in raw.split(sep)) {
        final formatted = formatVideoMetadata(part, now: now);
        if (formatted.endsWith(' 전')) return formatted;
      }
    }
    return null;
  }

  String get displayTitle => title ?? track.title;
  String get displayChannel => channelTitle ?? track.artist;
  String? get displaySubscribers => subscribers
      ?.replaceAll(
        RegExp(r'^구독자\s*|\s*subscribers?$|명$', caseSensitive: false),
        '',
      )
      .trim();
  List<String> get displayMetadata => facts
      .where(
        (fact) => !RegExp(r'likes?|좋아요', caseSensitive: false).hasMatch(fact),
      )
      .toList(growable: false);
  String? get displayedLikes =>
      rating == 'LIKE' ? likeCountLiked ?? likeCount : likeCount;
  String get url => 'https://www.youtube.com/watch?v=${track.id}';
  List<String> get tags =>
      RegExp(r'(?:^|\s)(#[^\s#]+)')
          .allMatches(description ?? '')
          .map((match) => match.group(1)!)
          .toSet()
          .take(3)
          .toList(growable: false);
  VideoChapter? chapterAt(int posMs) =>
      chapters.where((chapter) => chapter.startMs <= posMs).lastOrNull;
  VideoChapter? get currentChapter => chapterAt(positionMs);

  void load() {
    unawaited(loadDetails());
    unawaited(_loadRelated());
    unawaited(_loadStoryboard());
  }

  Future<void> _loadStoryboard() async {
    try {
      final data = await _requests.run('storyboard', {
        'op': 'video_storyboard',
        'video_id': track.id,
      });
      if (_disposed) return;
      final parsed = VideoStoryboard.parse(data['spec'] as String?);
      if (parsed != null) {
        storyboard = parsed;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> loadDetails() async {
    try {
      final data = await _requests.run('details', {
        'op': 'video_details',
        'video_id': track.id,
      });
      if (_disposed) return;
      detailsError = null;
      title = data['title'] as String?;
      channelTitle = data['channel_title'] as String?;
      subscribers = data['subscribers'] as String?;
      avatar = data['avatar'] as String?;
      description = data['description'] as String?;
      commentsCount = data['comments_count'] as String?;
      commentsContinuation = data['comments_continuation'] as String?;
      likeCount = data['like_count'] as String?;
      likeCountLiked = data['like_count_liked'] as String?;
      rating = data['like_status'] as String? ?? 'INDIFFERENT';
      _rateTokens =
          (data['rate_tokens'] as Map?)?.cast<String, String>() ?? const {};
      rawFacts = rows(data['facts'])
          .map(
            (fact) => (
              value: '${fact['value'] ?? ''}',
              label: '${fact['label'] ?? ''}',
            ),
          )
          .toList();
      final now = DateTime.now();
      final feedAge = _trackPublishedAge(now);
      facts = rawFacts
          .map((fact) {
            if (RegExp(
              r'views?|조회수',
              caseSensitive: false,
            ).hasMatch(fact.label)) {
              return formatVideoMetadata(
                fact.value,
                now: now,
                allowBareViews: true,
              );
            }
            final valueAge = formatVideoMetadata(fact.value, now: now);
            if (valueAge.endsWith(' 전')) return valueAge;
            final date = parseVideoPublicationDate(fact.value);
            if (date != null) {
              return valueAge == '오늘' && feedAge != null ? feedAge : valueAge;
            }
            final combined = [
              fact.value,
              fact.label,
            ].where((text) => text.isNotEmpty).join(' ');
            final formatted = formatVideoMetadata(combined, now: now);
            if (formatted != combined) {
              return formatted == '오늘' && feedAge != null ? feedAge : formatted;
            }
            final reversed = [
              fact.label,
              fact.value,
            ].where((text) => text.isNotEmpty).join(' ');
            final reversedFormatted = formatVideoMetadata(reversed, now: now);
            if (reversedFormatted != reversed) {
              return reversedFormatted == '오늘' && feedAge != null
                  ? feedAge
                  : reversedFormatted;
            }
            final age = formatVideoMetadata(fact.label, now: now);
            if (age.endsWith(' 전')) return age;
            return valueAge == fact.value ? combined : valueAge;
          })
          .where((text) => text.isNotEmpty)
          .toList();
      if (feedAge != null &&
          !facts.any((text) => text.endsWith(' 전') || text == '오늘')) {
        facts.add(feedAge);
      }
      chapters =
          rows(data['chapters'])
              .map(
                (item) => (
                  title: '${item['title'] ?? ''}',
                  startMs: (item['start_ms'] as num?)?.toInt() ?? 0,
                ),
              )
              .toList()
            ..sort((a, b) => a.startMs.compareTo(b.startMs));
      if (chapters.isEmpty) {
        chapters = [
          for (final line in (description ?? '').split('\n'))
            if (videoTimestampPattern.firstMatch(line) case final match?)
              (
                title: line.substring(match.end).trim(),
                startMs: videoTimestampMs(match.group(0)!)!,
              ),
        ];
      }
      _notifyContent();
      if (data['channel_url'] case final String url) {
        unawaited(_loadChannel(url));
      }
      if (commentsContinuation != null && comments.isEmpty) {
        unawaited(loadMoreComments());
      }
    } catch (_) {
      if (!_disposed) {
        detailsError = '영상 정보를 불러오지 못했습니다.';
        _notifyContent();
      }
    }
  }

  Future<void> _loadChannel(String url) async {
    try {
      final data = await _requests.run('channel', {
        'op': 'video_channel',
        'url': url,
      });
      if (_disposed) return;
      channelHandle = data['handle'] as String?;
      channelTitle ??= data['title'] as String?;
      channelId = data['id'] as String?;
      subscribed = data['subscribed'] as bool?;
      subscribers ??= data['subscribers'] as String?;
      avatar ??= data['avatar'] as String?;
      _notifyContent();
    } catch (_) {}
  }

  Future<void> _loadRelated() async {
    try {
      final data = await _requests.run('related', {
        'op': 'related_videos',
        'video_id': track.id,
      });
      if (_disposed) return;
      related = rows(data['videos'])
          .map(
            (item) => (
              track: TrackItem.fromCoreJson(item),
              line1: item['line1'] as String?,
              line2: item['line2'] as String?,
            ),
          )
          .where((item) => item.track.id.isNotEmpty)
          .toList();
      _notifyContent();
    } catch (_) {}
  }

  ValueListenable<String?> relatedAvatarListenable(String url) {
    final target = url.trim();
    return _relatedAvatarNotifiers.putIfAbsent(
      target,
      () => ValueNotifier<String?>(relatedAvatars[target]),
    );
  }

  void ensureRelatedAvatar(String? url) {
    final target = url?.trim();
    if (target == null ||
        target.isEmpty ||
        relatedAvatars.containsKey(target) ||
        !_pendingRelatedAvatars.add(target)) {
      return;
    }
    unawaited(() async {
      try {
        final data = await _requests.run(target, {
          'op': 'video_channel',
          'url': target,
        });
        if (_disposed) return;
        final resolved = (data['avatar'] as String?)?.trim() ?? '';
        relatedAvatars[target] = resolved;
        _relatedAvatarNotifiers
                .putIfAbsent(target, () => ValueNotifier<String?>(null))
                .value =
            resolved;
      } catch (_) {
      } finally {
        _pendingRelatedAvatars.remove(target);
      }
    }());
  }

  Future<void> loadMoreComments({String? sortToken}) async {
    final reset = sortToken != null;
    if (reset) {
      _commentGeneration++;
      selectedCommentSort = sortToken;
      commentsContinuation = sortToken;
      comments = const [];
      replies.clear();
      _commentCursors.clear();
    }
    final cursor = sortToken ?? commentsContinuation;
    if (cursor == null || (!reset && loadingComments) || _disposed) return;
    final generation = _commentGeneration;
    _commentCursors.add(cursor);
    loadingComments = true;
    commentsError = null;
    _notifyContent();
    try {
      final data = await _requests.run('comments', {
        'op': 'video_comments',
        'continuation': cursor,
      });
      if (_disposed || generation != _commentGeneration) return;
      commentsCount ??= data['count'] as String?;
      createCommentToken =
          data['create_token'] as String? ?? createCommentToken;
      composerPlaceholder =
          data['composer_placeholder'] as String? ?? composerPlaceholder;
      final sorts = rows(data['sort'])
          .map(
            (item) => (
              title: '${item['title'] ?? ''}',
              token: '${item['token'] ?? ''}',
              selected: item['selected'] == true,
            ),
          )
          .where((item) => item.token.isNotEmpty)
          .toList();
      if (sorts.isNotEmpty) commentSort = sorts;
      final next = data['continuation'] as String?;
      commentsContinuation =
          next != null && next != cursor && _commentCursors.add(next)
          ? next
          : null;
      final merged = {for (final comment in comments) comment.id: comment};
      for (final item in rows(data['comments'])) {
        final comment = VideoComment.fromJson(item);
        merged[comment.id] = comment;
      }
      comments = merged.values.toList();
    } catch (_) {
      if (!_disposed && generation == _commentGeneration) {
        commentsError = '댓글을 불러오지 못했습니다.';
      }
    } finally {
      if (!_disposed && generation == _commentGeneration) {
        loadingComments = false;
        _notifyContent();
      }
    }
  }

  void toggleReplies(VideoComment comment) {
    final thread = replies.putIfAbsent(
      comment.id,
      () => VideoReplyThread(comment.repliesContinuation),
    );
    thread.expanded = !thread.expanded;
    _notifyContent();
    if (thread.expanded && !thread.requested) unawaited(loadReplies(comment));
  }

  Future<void> loadReplies(VideoComment comment) async {
    final thread = replies.putIfAbsent(
      comment.id,
      () => VideoReplyThread(comment.repliesContinuation),
    );
    final cursor = thread.continuation;
    if (cursor == null || thread.loading || _disposed) return;
    thread.loading = true;
    thread.error = null;
    thread.requested = true;
    _notifyContent();
    thread.seenCursors.add(cursor);
    try {
      final data = await core.invoke({
        'op': 'video_comments',
        'continuation': cursor,
      });
      if (_disposed || !identical(replies[comment.id], thread)) return;
      final merged = {for (final item in thread.comments) item.id: item};
      for (final item in rows(data['comments'])) {
        final reply = VideoComment.fromJson(item);
        merged[reply.id] = reply;
      }
      thread.comments = merged.values.toList();
      final next = data['continuation'] as String?;
      thread.continuation =
          next != null && next.isNotEmpty && thread.seenCursors.add(next)
          ? next
          : null;
    } catch (_) {
      thread.error = '답글을 불러오지 못했습니다.';
    } finally {
      thread.loading = false;
      if (!_disposed) _notifyContent();
    }
  }

  Future<void> sendComment(String text, {VideoComment? replyTo}) async {
    final token = replyTo?.replyToken ?? createCommentToken;
    if (token == null || text.trim().isEmpty || sendingComment || _disposed) {
      return;
    }
    sendingComment = true;
    _notifyContent();
    try {
      final data = await core.invoke({
        'op': replyTo == null ? 'video_comment_create' : 'video_comment_reply',
        'token': token,
        'text': text.trim(),
      });
      if (_disposed) return;
      if (data['comment'] case final Map<String, dynamic> raw) {
        final comment = VideoComment.fromJson(raw);
        if (replyTo == null) {
          comments = [comment, ...comments];
        } else {
          final thread = replies.putIfAbsent(
            replyTo.id,
            () => VideoReplyThread(replyTo.repliesContinuation),
          );
          thread.expanded = true;
          thread.comments = [...thread.comments, comment];
        }
      }
    } finally {
      sendingComment = false;
      if (!_disposed) _notifyContent();
    }
  }

  Future<void> rateComment(VideoComment comment, bool like) async {
    final token = like
        ? (comment.liked ? comment.unlikeToken : comment.likeToken)
        : (comment.disliked ? comment.undislikeToken : comment.dislikeToken);
    if (token == null || _disposed) return;
    await core.invoke({'op': 'video_comment_action', 'token': token});
    if (_disposed) return;
    final updated = comment.withRating(
      liked: like ? !comment.liked : false,
      disliked: like ? false : !comment.disliked,
    );
    comments = [
      for (final item in comments)
        if (item.id == comment.id) updated else item,
    ];
    for (final thread in replies.values) {
      thread.comments = [
        for (final item in thread.comments)
          if (item.id == comment.id) updated else item,
      ];
    }
    _notifyContent();
  }

  bool canRate(String value) =>
      _rateTokens.containsKey(rating == value ? 'INDIFFERENT' : value);
  Future<void> rate(String value) async {
    final target = rating == value ? 'INDIFFERENT' : value;
    final token = _rateTokens[target];
    if (token == null || updatingRating || _disposed) return;
    updatingRating = true;
    _notifyContent();
    try {
      await core.invoke({
        'op': 'rate_video',
        'video_id': track.id,
        'status': target,
        'token': token,
      });
      if (!_disposed) rating = target;
    } finally {
      updatingRating = false;
      if (!_disposed) _notifyContent();
    }
  }

  Future<void> toggleSubscription() async {
    final id = channelId, current = subscribed;
    if (id == null || current == null || updatingSubscription || _disposed) {
      return;
    }
    updatingSubscription = true;
    _notifyContent();
    try {
      await core.invoke({
        'op': 'subscribe_video_channel',
        'channel_id': id,
        'subscribed': !current,
      });
      if (!_disposed) subscribed = !current;
    } finally {
      updatingSubscription = false;
      if (!_disposed) _notifyContent();
    }
  }

  static Iterable<Map<String, dynamic>> rows(Object? items) => items is List
      ? items.whereType<Map>().map((item) => Map<String, dynamic>.from(item))
      : const [];

  void bindPlayer(int id) {
    if (_disposed) return;
    _player?.setMethodCallHandler(null);
    _player = MethodChannel('io.replicamedia.replica/inline-video/$id');
    _player!.setMethodCallHandler((call) async {
      if (_disposed) return;
      if (call.method == 'state' && call.arguments is Map) {
        updatePlaybackState(Map<String, dynamic>.from(call.arguments as Map));
      }
      if (call.method == 'playback') _updatePlaying(call.arguments == true);
      if (call.method == 'ended' && !_endDelivered) {
        _endDelivered = true;
        ended = true;
        notifyListeners();
        if (autoplay || alwaysNotifyEnded) onEnded?.call();
      }
    });
    unawaited(_readState());
  }

  Future<void> _readState() async {
    try {
      final state = await _player?.invokeMapMethod<String, dynamic>('state');
      if (state != null && !_disposed) updatePlaybackState(state);
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }

  void _updatePlaying(bool value) {
    if (playing == value) return;
    playing = value;
    if (value) onPlaying();
    notifyListeners();
  }

  void updatePlaybackState(Map<String, dynamic> state) {
    if (_disposed) return;
    final updateQualities = state.containsKey('qualities');
    final updateCaptions = state.containsKey('captionTracks');
    if (state.containsKey('captionLines')) {
      final next = rows(state['captionLines'])
          .map((item) => '${item['text'] ?? ''}')
          .where((text) => text.isNotEmpty)
          .toList();
      if (!listEquals(captionLines, next)) _captionText.value = next;
      if (state.length == 1) return;
    }
    _playerState.addAll(state);
    state = _playerState;
    final wasPlaying = playing;
    playing = state['playing'] == true;
    isLive = state['isLive'] == true || track.isLive;
    positionMs = (state['positionMs'] as num?)?.toInt() ?? positionMs;
    durationMs = (state['durationMs'] as num?)?.toInt() ?? durationMs;
    bufferedPositionMs =
        (state['bufferedPositionMs'] as num?)?.toInt() ?? bufferedPositionMs;
    seekable = state['seekable'] == true;
    buffering = state['buffering'] == true;
    ended = state['ended'] == true;
    if (!ended) _endDelivered = false;
    speed = (state['speed'] as num?)?.toDouble() ?? speed;
    quality = state['quality'] as String? ?? quality;
    actualQuality = state['actualQuality'] as String? ?? actualQuality;
    if (updateQualities) {
      final next = rows(state['qualities'])
          .map((item) => (id: '${item['id']}', label: '${item['label']}'))
          .toList();
      if (!listEquals(qualities, next)) qualities = next;
    }
    captionsEnabled = state['captionsEnabled'] == true;
    captionId = state['captionId'] as String?;
    if (updateCaptions) {
      final next = rows(state['captionTracks'])
          .map(
            (item) => (
              id: '${item['id']}',
              label: '${item['label']}',
              languageCode: '${item['languageCode'] ?? ''}',
              automatic: item['automatic'] == true,
            ),
          )
          .toList();
      if (!listEquals(captionTracks, next)) captionTracks = next;
    }
    final rawTextureId = state['textureId'];
    final rawAspect = state['videoAspect'];
    final (id, aspect) = videoSurface.value;
    videoSurface.value = (
      rawTextureId is num ? rawTextureId.toInt() : id,
      rawAspect is num && rawAspect.isFinite && rawAspect > 0
          ? rawAspect.toDouble()
          : aspect,
    );
    playbackError = state['error'] as String?;
    if (!wasPlaying && playing) onPlaying();
    if (!_resumeApplied && !isLive && durationMs > 0) {
      _resumeApplied = true;
      int? target;
      if (initialPositionMs != null) {
        if (initialPositionMs! >= 3000 &&
            initialPositionMs! < durationMs - 3000) {
          target = initialPositionMs!;
        } else if (nativeStartPositionMs >= durationMs - 3000 &&
            positionMs >= durationMs - 3000 &&
            _pendingSeek == null) {
          unawaited(seekTo(0));
        }
      } else {
        final serverPercent = track.watchedPercent ?? 0;
        if (serverPercent >= 2 && serverPercent <= 96) {
          final estimated = (durationMs * serverPercent / 100).round();
          if (estimated >= 3000 && estimated < durationMs - 3000) {
            target = estimated;
          }
        }
      }
      if (target != null && positionMs < 2500 && _pendingSeek == null) {
        unawaited(seekTo(target));
      }
    }
    if (seekable && _pendingSeek != null) {
      final position = _pendingSeek!;
      _pendingSeek = null;
      unawaited(seekTo(position));
    }
    if (!isLive && durationMs > 0) {
      if (ended) {
        _lastReportedBucket = durationMs ~/ 2000;
        onProgressChanged?.call(track.id, durationMs, durationMs, true, true);
      } else if (positionMs >= 1000) {
        final bucket = positionMs ~/ 2000;
        if (bucket != _lastReportedBucket || (wasPlaying && !playing)) {
          _lastReportedBucket = bucket;
          onProgressChanged?.call(
            track.id,
            positionMs,
            durationMs,
            false,
            wasPlaying && !playing,
          );
        }
      }
    }
    notifyListeners();
  }

  void toggleAutoplay() {
    autoplay = !autoplay;
    onAutoplayChanged?.call(autoplay);
    notifyListeners();
  }

  Future<void> seekTo(int position) async {
    final target = durationMs > 0
        ? position.clamp(0, durationMs)
        : position.clamp(0, 1 << 52);
    positionMs = target;
    if (!seekable) {
      _pendingSeek = target;
      notifyListeners();
      return;
    }
    await command('seek', {'positionMs': target});
    notifyListeners();
  }

  Future<void> setSpeed(double value) => command('setSpeed', {'speed': value});
  Future<void> setQuality(String value) =>
      command('setQuality', {'quality': value});

  Future<void> updateNetworkQualities({
    String? wifiQuality,
    String? mobileQuality,
  }) {
    this.wifiQuality = wifiQuality;
    this.mobileQuality = mobileQuality;
    return command('setNetworkQualities', {
      'wifi_quality': wifiQuality,
      'mobile_quality': mobileQuality,
    });
  }

  Future<void> selectCaption(String? id) => command('setCaption', {'id': id});
  Future<void> toggleCaptions() =>
      command('setCaptionsEnabled', {'enabled': !captionsEnabled});
  Future<void> play() => command('play');
  Future<void> pause() => command('pause');
  Future<void> replay() async {
    ended = false;
    positionMs = 0;
    notifyListeners();
    await seekTo(0);
    await play();
  }

  Future<void> togglePlayback() =>
      ended && !playing ? replay() : command(playing ? 'pause' : 'play');
  Future<void> command(String method, [Map<String, dynamic>? arguments]) async {
    try {
      final result = await _player?.invokeMethod<Object?>(method, arguments);
      if (result is Map && !_disposed) {
        updatePlaybackState(Map<String, dynamic>.from(result));
      }
    } on PlatformException catch (error) {
      if (!_disposed) {
        playbackError = error.message;
        notifyListeners();
      }
    } on MissingPluginException {
      return;
    }
  }

  @override
  void dispose() {
    if (!isLive && durationMs > 0 && (ended || positionMs >= 1000)) {
      onProgressChanged?.call(
        track.id,
        ended ? durationMs : positionMs,
        durationMs,
        ended,
        true,
      );
    }
    _disposed = true;
    _requests.cancelAll();
    for (final notifier in _relatedAvatarNotifiers.values) {
      notifier.dispose();
    }
    _relatedAvatarNotifiers.clear();
    videoSurface.dispose();
    contentChanges.dispose();
    _captionText.dispose();
    controlsChanges.dispose();
    _player?.setMethodCallHandler(null);
    super.dispose();
  }
}

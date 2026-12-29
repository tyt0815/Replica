import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/error_reporter.dart';
import '../core/json_storage.dart';
import '../core/backend_request_scope.dart';
import '../core/platform_adapters.dart';
import '../core/replica_music_core.dart';
import '../core/thumbnail_cache.dart';
import '../models/library_models.dart';
import '../models/account_playlist.dart';
import '../models/music_feed.dart';
import '../playback/download_manager.dart';
import '../playback/download_index.dart';
import '../playback/download_scheduler.dart';
import '../playback/storage_cleanup_service.dart';
import '../playback/playlist_repository.dart';
import '../playback/playback_persistence.dart';
import '../playback/replica_audio_handler.dart';
import '../theme/replica_theme.dart';
import 'coss_components.dart';
import 'media_workspace.dart';
import 'now_playing_sheet.dart';
import 'video_network_image.dart';
import 'video_playlist_panel.dart';
import 'video_watch_pane.dart';
import 'account_playlist_card.dart';
import 'cancelable_refresh_indicator.dart';
import 'channel_page.dart';
import 'music_discovery_shelf.dart';
import 'replica_back_button.dart';
import 'replica_button_surface.dart';
import 'replica_window.dart';

enum _SettingsSection { appInfo, display, quality, storage }

enum _MediaWindow { music, video }

enum _PlaylistAutoDownload {
  off('안 함'),
  wifiOnly('Wi-Fi에서만'),
  always('항상');

  const _PlaylistAutoDownload(this.label);

  final String label;
}

class ReplicaMusicApp extends StatefulWidget {
  const ReplicaMusicApp({
    super.key,
    required this.core,
    this.adapters,
    this.audioEngine,
    this.audioServiceHandler,
    this.fileExistsOverride,
    this.jsonStore,
  });

  final ReplicaMusicCoreBridge core;
  final PlatformAdapters? adapters;
  final AudioEngineBackend? audioEngine;
  final ReplicaAudioServiceHandler? audioServiceHandler;
  final bool Function(String path)? fileExistsOverride;
  final JsonFileStore? jsonStore;

  @override
  State<ReplicaMusicApp> createState() => _ReplicaMusicAppState();
}

class _ReplicaMusicAppState extends State<ReplicaMusicApp>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  late final PlatformAdapters _adapters;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey _workspaceKey = GlobalKey();
  late final _lightTheme = buildReplicaLightTheme();
  late final _darkTheme = buildReplicaDarkTheme();
  bool _showAllPlaylists = false;
  _SettingsSection? _settingsSection;
  bool _showSettings = false;
  bool _showWatchHistory = false;
  AccountPlaylist? _selectedAccountPlaylist;
  final _accountPlaylists = _AccountPlaylistFeed();
  final _accountPlaylistVideos = _VideoFeed();
  List<MusicFeedSection> _popularMusic = const [];
  final Map<String, ({List<MusicFeedSection> sections, String? notice})>
  _popularMusicByCountry = {};
  static const int _maxCachedMusicCountries = 8;
  bool _popularMusicLoading = false;
  bool _popularMusicRefreshing = false;
  String? _popularMusicError;
  String? _popularMusicNotice;
  int _popularMusicGeneration = 0;
  String? _selectedMusicCountry;
  List<String> _favoriteMusicCountries = const [];
  List<({String code, String label})> _availableMusicRegions =
      _defaultMusicRegions;
  bool _musicRegionsLoaded = false;

  static const List<({String code, String label})> _defaultMusicRegions = [
    (code: 'KR', label: '대한민국'),
    (code: 'JP', label: '일본'),
    (code: 'US', label: '미국'),
    (code: 'GB', label: '영국'),
    (code: 'TW', label: '대만'),
    (code: 'HK', label: '홍콩'),
    (code: 'VN', label: '베트남'),
    (code: 'TH', label: '태국'),
    (code: 'ID', label: '인도네시아'),
    (code: 'PH', label: '필리핀'),
    (code: 'SG', label: '싱가포르'),
    (code: 'MY', label: '말레이시아'),
    (code: 'IN', label: '인도'),
    (code: 'AU', label: '호주'),
    (code: 'CA', label: '캐나다'),
    (code: 'DE', label: '독일'),
    (code: 'FR', label: '프랑스'),
    (code: 'ES', label: '스페인'),
    (code: 'IT', label: '이탈리아'),
    (code: 'NL', label: '네덜란드'),
    (code: 'SE', label: '스웨덴'),
    (code: 'PL', label: '폴란드'),
    (code: 'BR', label: '브라질'),
    (code: 'MX', label: '멕시코'),
    (code: 'AR', label: '아르헨티나'),
    (code: 'TR', label: '튀르키예'),
  ];
  MusicFeedPlaylist? _selectedMusicPlaylist;
  final _musicPlaylistFeed = _VideoFeed();
  static const double _thumbnailRadius = 5.0;
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static const String _allSongsPlaylistId = '__local_all_songs__';
  static const String _localHistoryPlaylistId = '__local_history_rm__';
  static const String _historyTitle = '기록';

  bool _videoAutoplay = true;
  String _mobileVideoQuality = 'hd1080';
  String _wifiVideoQuality = 'hd1080';
  ThemeMode _themeMode = ThemeMode.system;
  bool _initialUiReady = false;
  bool _firstFrameDeferred = false;
  String _audioFormat = 'opus';
  int _autoDeleteUnusedDays = 0;
  int _maxStorageGb = 0;
  int _tabIndex = 1;
  bool _isNowPlayingOpen = false;
  bool _nowPlayingOnRight = false;
  bool _musicDockDismissed = false;
  VideoPlaylistQueue? _videoPlaylistQueue;
  bool _videoExpanded = false;
  bool _videoFullscreen = false;
  bool _inSystemPip = false;
  static const bool _defaultVideoOnLeft = false;
  bool _videoOnLeft = _defaultVideoOnLeft;
  final _pipSize = PipSizeController();
  double? _mediaSwapStartValue;
  double? _splitSwapStartValue;
  static const double _musicDockMinWidth = 186.0;

  StreamSubscription<bool>? _pipSubscription;
  _MediaWindow _preferredMedia = _MediaWindow.music;
  VideoWatchSession? _video;
  final _videoSurfaceKey = GlobalKey();
  late AppEnvironmentInfo _env = AppEnvironmentInfo(
    version: widget.core.coreVersion,
    cacheDir: '',
    storageDir: '',
  );
  Map<String, dynamic>? _webSession;
  String? _accountName;
  String? _accountHandle;
  String? _accountAvatarUrl;

  List<PlaylistItem> _rawPlaylists = initialLocalPlaylists();
  List<TrackItem> get _downloadedTracks => _downloadManager.downloadedTracks;
  int _downloadCount = 0;
  final _searchFeed = _VideoFeed();
  final _homeFeed = _VideoFeed();
  final _subscriptionsFeed = _VideoFeed();
  final _channelFeeds = <String, _VideoFeed>{};
  _VideoFeed? get _activeChannelFeed =>
      _channelFeeds[_selectedSubscriptionChannel?.id];
  void _discardChannelFeed(_VideoFeed feed) {
    _requests.cancel(feed);
    feed.generation++;
    feed.scroll.dispose();
  }

  void _clearChannelFeeds() {
    for (final feed in _channelFeeds.values) {
      _discardChannelFeed(feed);
    }
    _channelFeeds.clear();
  }

  List<({String id, String title, String url, String avatar, bool isLive})>
  _subscribedChannels = const [];
  ({String id, String title, String url, String avatar, bool isLive})?
  _selectedSubscriptionChannel;
  final Set<String> _unsubscribedChannelIds = {};
  final Set<String> _updatingSubscriptionChannelIds = {};
  bool _showAllSubscriptions = false;
  final Map<int, List<_TabStackEntry>> _channelStacks = {};
  static const double _splitDividerGap = 8.0;
  static const double _defaultSplitWorkspaceWidth = 330.0;
  static const double _minSplitPaneWidth = 260.0;
  static const double _maxSplitWorkspaceWidth = 600.0;
  double _splitWorkspaceWidth = _defaultSplitWorkspaceWidth;
  final _watchHistoryFeed = _VideoFeed();
  final Map<String, ValueNotifier<String?>> _channelAvatars = {};
  final Set<String> _pendingChannelAvatars = {};
  final List<String> _queuedChannelAvatars = [];
  int _activeChannelAvatarRequests = 0;
  static const int _maxConcurrentChannelAvatarRequests = 3;
  final Map<String, ({String url, String title, String? avatar})>
  _resolvedTrackChannels = {};
  String? _searchQuery;
  Map<String, int> _lastPlayedMs = {};
  Map<String, ({int positionMs, int durationMs, int percent, int updatedAt})>
  _videoWatchProgress = {};
  final ValueNotifier<Map<String, int>> _videoWatchedPercents = ValueNotifier(
    const {},
  );
  Timer? _videoProgressSaveTimer;
  String? _selectedPlaylistId;
  bool _isEditingPlaylist = false;
  bool _isSavingPlaylistEdit = false;
  List<TrackItem> _editingTracks = const [];
  final Set<TrackItem> _selectedEditingTracks = {};
  final Map<String, _PlaylistAutoDownload> _autoDownloadByPlaylist = {};
  bool _isSavingPlaylistSettings = false;
  late final _storageCleanup = StorageCleanupService(
    core: widget.core,
    downloads: _downloadManager,
    activeTrackId: () => _playback.activeTrack?.id,
  );
  int _cachedDownloadedBytes = 0;
  int _sessionGeneration = 0;
  Set<String> _downloadingTrackIds = {};
  List<TrackItem> _downloadingTracks = const [];
  final Map<String, int> _syncingPlaylistCounts = {};
  final Map<String, Future<void>> _inFlightPlaylistLoads = {};
  final Map<String, List<void Function(List<TrackItem>)>>
  _playlistPageListeners = {};
  bool _saveVideoSheetOpen = false;
  final Set<String> _loadedRemotePlaylistIds = {};
  final Set<String> _refreshingPlaylistIds = {};
  final Map<String, ({int done, int total})> _playlistDownloadProgress = {};
  final Set<String> _cancelledBulkPlaylists = {};
  late final _playlistRepository = PlaylistRepository(_requests);
  late final _requests = BackendRequestScope(widget.core);
  late final _jsonStore = widget.jsonStore ?? JsonFileStore();

  bool _isTrackDownloading(String trackId) =>
      _downloadingTrackIds.contains(trackId);

  bool _isPlaylistSyncing(String playlistId) =>
      (_syncingPlaylistCounts[playlistId] ?? 0) > 0;

  void _beginPlaylistSync(String playlistId) {
    if (!mounted) {
      return;
    }
    setState(() {
      _syncingPlaylistCounts[playlistId] =
          (_syncingPlaylistCounts[playlistId] ?? 0) + 1;
    });
  }

  void _endPlaylistSync(String playlistId) {
    if (!mounted) {
      return;
    }
    setState(() {
      final next = (_syncingPlaylistCounts[playlistId] ?? 1) - 1;
      if (next <= 0) {
        _syncingPlaylistCounts.remove(playlistId);
      } else {
        _syncingPlaylistCounts[playlistId] = next;
      }
    });
  }

  late final DownloadManager _downloadManager;
  late final PlaybackPersistence _playbackPersistence;
  late final ReplicaPlaybackController _playback;
  late final ErrorReporter _errorReporter;
  int _errorLogCount = 0;
  bool _isSyncingPlaylists = false;
  bool _isCheckingUpdate = false;
  bool _isUpdatingApp = false;
  String? _toastMessage;
  Timer? _toastTimer;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchSuggestTimer;
  int _searchSuggestSeq = 0;
  List<String> _searchSuggestions = const [];
  bool _showSearchSuggestions = false;
  final ScrollController _libraryScrollController = ScrollController();
  final ScrollController _detailScrollController = ScrollController();
  final _settingsScrollController = ScrollController();
  final _myPageScrollController = ScrollController();
  late final AnimationController _nowPlayingSheetController;
  late final AnimationController _videoSheetController;
  late final AnimationController _mediaSwapController;
  late final AnimationController _splitSwapController;
  late final AnimationController _splitMediaController;
  late final AnimationController _pipDismissController;
  late final AnimationController _musicDismissController;
  bool _splitTransitionToVideo = false;
  final ValueNotifier<bool> _videoOverlayMounted = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _musicOverlayMounted = ValueNotifier<bool>(false);

  static const List<({String id, String label})> _videoQualityOptions = [
    (id: 'auto', label: '자동'),
    (id: 'hd2160', label: '4K (2160p)'),
    (id: 'hd1440', label: '1440p'),
    (id: 'hd1080', label: '1080p'),
    (id: 'hd720', label: '720p'),
    (id: 'large', label: '480p'),
    (id: 'medium', label: '360p'),
    (id: 'small', label: '240p'),
    (id: 'tiny', label: '144p'),
  ];

  static String _normalizeVideoQuality(Object? raw) {
    final value = raw is String ? raw.trim() : '';
    if (value == 'auto_resolution') return 'auto';
    if (_videoQualityOptions.any((option) => option.id == value)) {
      return value;
    }
    return 'hd1080';
  }

  static String _videoQualityLabel(String id) =>
      _videoQualityOptions
          .where((option) => option.id == id)
          .firstOrNull
          ?.label ??
      '1080p';

  TrackItem? get _activeTrack => _playback.activeTrack;
  bool get _isPlaying => _playback.isPlaying;
  bool get _isDownloadingTrack => _playback.isLoading;
  bool get _hasPreviousTrack => _playback.hasPrevious;
  bool get _hasNextTrack => _playback.hasNext;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.deferFirstFrame();
    _firstFrameDeferred = true;
    WidgetsBinding.instance.addObserver(this);
    _searchFeed.scroll.addListener(() => _maybeLoadMoreVideos(_searchFeed));
    _searchFocusNode.addListener(_onSearchFocusChanged);
    _homeFeed.scroll.addListener(() => _maybeLoadMoreVideos(_homeFeed));
    _subscriptionsFeed.scroll.addListener(
      () => _maybeLoadMoreVideos(_subscriptionsFeed),
    );

    _watchHistoryFeed.scroll.addListener(
      () => _maybeLoadMoreVideos(_watchHistoryFeed),
    );
    _myPageScrollController.addListener(_maybeLoadMoreAccountPlaylists);
    _musicPlaylistFeed.scroll.addListener(_maybeLoadMoreMusicPlaylist);
    _accountPlaylistVideos.scroll.addListener(
      () => _maybeLoadMoreVideos(_accountPlaylistVideos),
    );
    _nowPlayingSheetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 240),
    )..addListener(_syncOverlayMounts);
    _videoSheetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 240),
    )..addListener(_syncOverlayMounts);
    _mediaSwapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: _defaultVideoOnLeft ? 0.0 : 1.0,
    );
    _splitSwapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: _nowPlayingOnRight ? 1.0 : 0.0,
    );
    _splitMediaController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 0.0,
    );
    _pipDismissController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 0.0,
    );
    _musicDismissController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 0.0,
    );
    _adapters = widget.adapters ?? PlatformAdapters();
    _pipSubscription = _adapters.pipModeStream.listen((inPip) {
      if (!mounted) return;
      final wasInPip = _inSystemPip;
      setState(() => _inSystemPip = inPip);
      _syncOverlayMounts();
      if (wasInPip && !inPip) {
        final lifecycle = WidgetsBinding.instance.lifecycleState;
        if (lifecycle == AppLifecycleState.paused ||
            lifecycle == AppLifecycleState.hidden) {
          unawaited(_video?.pause());
        }
      }
    });
    _errorReporter = ErrorReporter(core: widget.core);
    _downloadManager = DownloadManager(
      core: widget.core,
      getStorageDir: () => _env.storageDir,
      ensureStoragePermission: _ensureStoragePermissionForDownload,
      getPreferredAudioFormat: () => _audioFormat,
      fileExistsOverride: widget.fileExistsOverride,
      onDownloadedListChanged: () {
        if (!mounted) {
          return;
        }
        final count = _downloadManager.library.count;
        final grew = count > _downloadCount;
        setState(() {
          _downloadCount = count;
          _cachedDownloadedBytes = _downloadManager.library.totalBytes;
        });
        if (grew && _playlistDownloadProgress.isEmpty) {
          unawaited(_runStorageCleanup());
        }
      },
      onDownloadingIdsChanged: (ids) {
        if (!mounted) {
          return;
        }
        setState(() => _downloadingTrackIds = ids);
      },
      onDownloadingTracksChanged: (tracks) {
        if (!mounted) {
          return;
        }
        setState(() => _downloadingTracks = tracks);
      },
    );
    _playbackPersistence = PlaybackPersistence(
      getDataDir: () => _env.effectiveDataDir,
      store: _jsonStore,
    );
    _playback = ReplicaPlaybackController(
      downloadManager: _downloadManager,
      persistence: _playbackPersistence,
      engine: widget.audioEngine,
      serviceHandler: widget.audioServiceHandler,
      onMessage: _showSnack,
      onError: (source, message, stackTrace) {
        unawaited(
          _recordErrorReport(
            source: source,
            message: message,
            stackTrace: stackTrace,
          ),
        );
      },
      onTrackPlayed: (track) {
        if (!mounted) {
          return;
        }
        _recordTrackPlayed(track);
      },
    );
    _playback.snapshot.addListener(_onPlaybackSnapshotChanged);
    unawaited(_playback.initialize());
    _bootstrap();
  }

  String? _lastUiTrackId;
  bool _lastUiPlaying = false;
  bool _lastUiLoading = false;
  int _lastUiQueueLen = 0;

  void _onPlaybackSnapshotChanged() {
    if (!mounted) {
      return;
    }
    final snap = _playback.snapshot.value;
    final trackId = snap?.track.id;
    final playing = snap?.isPlaying ?? false;
    final loading = snap?.isDownloading ?? false;
    final queueLen = snap?.queue.length ?? 0;
    if (trackId != _lastUiTrackId ||
        playing != _lastUiPlaying ||
        loading != _lastUiLoading ||
        queueLen != _lastUiQueueLen) {
      final musicStarted =
          playing && (!_lastUiPlaying || trackId != _lastUiTrackId);
      _lastUiTrackId = trackId;
      _lastUiPlaying = playing;
      _lastUiLoading = loading;
      _lastUiQueueLen = queueLen;
      if (musicStarted) unawaited(_video?.pause());
      setState(() {
        if (musicStarted) {
          _preferredMedia = _MediaWindow.music;
          _musicDockDismissed = false;
        }
      });
    }
  }

  void _selectTab(int index) {
    if (_tabIndex == index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _channelStacks[_tabIndex]?.removeWhere(
        (entry) => entry is _PendingChannelEntry,
      );
      _tabIndex = index;
    });
    if (index == 3 && !_homeFeed.requested) {
      unawaited(_loadVideoFeed(_homeFeed, reset: true));
    }
    if (index == 4 && _webSession != null && !_subscriptionsFeed.requested) {
      unawaited(_loadVideoFeed(_subscriptionsFeed, reset: true));
    }
    if (index == 0 && _webSession != null && !_watchHistoryFeed.requested) {
      unawaited(_loadVideoFeed(_watchHistoryFeed, reset: true));
    }
    if (index == 0 && _webSession != null && !_accountPlaylists.requested) {
      unawaited(_loadAccountPlaylists(reset: true));
    }
    if (index == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeLoadMoreAccountPlaylists();
      });
    }
  }

  void _onDockTabPressed(int index) {
    if (_tabIndex != index) {
      _selectTab(index);
      return;
    }
    if (_channelStackFor(index).isNotEmpty) {
      _clearChannelStack(index);
      return;
    }
    if (index == 4 &&
        (_showAllSubscriptions || _selectedSubscriptionChannel != null)) {
      setState(() {
        _showAllSubscriptions = false;
        _selectedSubscriptionChannel = null;
      });
      return;
    }
    if (index == 0 && _showSettings) {
      setState(() {
        _showSettings = false;
        _settingsSection = null;
      });
      return;
    }
    if (index == 0 && _showWatchHistory) {
      setState(() => _showWatchHistory = false);
      return;
    }
    if (index == 0 && _selectedAccountPlaylist != null) {
      _closeAccountPlaylist();
      return;
    }
    if (index == 1 && _selectedMusicPlaylist != null) {
      _closeMusicPlaylist();
      return;
    }
    if (index == 1 && (_showAllPlaylists || _selectedPlaylistId != null)) {
      if (_isSavingPlaylistEdit) return;
      setState(() {
        _showAllPlaylists = false;
        _selectedPlaylistId = null;
        _isEditingPlaylist = false;
        _editingTracks = const [];
        _selectedEditingTracks.clear();
      });
      return;
    }
    final controller = switch (index) {
      0 => _myPageScrollController,
      1 => _libraryScrollController,
      2 => _searchFeed.scroll,
      4 =>
        _selectedSubscriptionChannel != null
            ? _activeChannelFeed!.scroll
            : _subscriptionsFeed.scroll,
      _ => _homeFeed.scroll,
    };
    if (!controller.hasClients ||
        controller.offset <= controller.position.minScrollExtent) {
      return;
    }
    unawaited(
      controller.animateTo(
        controller.position.minScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(_playback.flushPersistence());
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshDownloadedTracks());
    }
  }

  @override
  void dispose() {
    _releaseFirstFrame();
    WidgetsBinding.instance.removeObserver(this);
    _pipSubscription?.cancel();
    _nowPlayingSheetController.removeListener(_syncOverlayMounts);
    _videoSheetController.removeListener(_syncOverlayMounts);
    _nowPlayingSheetController.dispose();
    _videoSheetController.dispose();
    _mediaSwapController.dispose();
    _splitSwapController.dispose();
    _splitMediaController.dispose();
    _pipDismissController.dispose();
    _musicDismissController.dispose();
    _requests.cancelAll();
    _pipSize.dispose();
    _videoOverlayMounted.dispose();
    _musicOverlayMounted.dispose();
    _video?.dispose();
    _playback.snapshot.removeListener(_onPlaybackSnapshotChanged);
    unawaited(_playback.dispose());
    _downloadManager.dispose();
    _toastTimer?.cancel();
    _videoProgressSaveTimer?.cancel();
    _videoWatchedPercents.dispose();
    _searchSuggestTimer?.cancel();
    _searchFocusNode.removeListener(_onSearchFocusChanged);
    _searchFocusNode.dispose();
    _searchController.dispose();
    _libraryScrollController.dispose();
    _detailScrollController.dispose();
    _searchFeed.scroll.dispose();
    _homeFeed.scroll.dispose();
    _subscriptionsFeed.scroll.dispose();
    _clearChannelFeeds();
    _watchHistoryFeed.scroll.dispose();
    _accountPlaylistVideos.scroll.dispose();
    for (final stack in _channelStacks.values) {
      for (final entry in stack) {
        if (entry is _PlaylistStackEntry) entry.feed.scroll.dispose();
      }
    }
    _musicPlaylistFeed.scroll.dispose();
    _settingsScrollController.dispose();
    _myPageScrollController.dispose();
    for (final notifier in _channelAvatars.values) {
      notifier.dispose();
    }
    _channelAvatars.clear();
    super.dispose();
  }

  File? _appSettingsFile() {
    final dir = _env.effectiveDataDir;
    if (dir.isEmpty) {
      return null;
    }
    return File('$dir${Platform.pathSeparator}app_settings.json');
  }

  File? _videoWatchProgressFile() {
    final dir = _env.effectiveDataDir;
    if (dir.isEmpty) {
      return null;
    }
    return File('$dir${Platform.pathSeparator}video_watch_progress.json');
  }

  File? _videoWatchPositionFile() {
    final dir = _env.effectiveDataDir;
    if (dir.isEmpty) {
      return null;
    }
    return File('$dir${Platform.pathSeparator}video_watch_position.json');
  }

  Future<void>? _videoProgressLoad;
  String? _pendingActiveVideoPositionId;

  Future<void> _loadVideoWatchProgress() async {
    final file = _videoWatchProgressFile();
    if (file == null) return;
    try {
      final loaded =
          <
            String,
            ({int positionMs, int durationMs, int percent, int updatedAt})
          >{};
      final raw = await _jsonStore.read(file);
      if (!mounted) return;
      if (raw is Map<String, dynamic>) {
        for (final entry in raw.entries) {
          final v = entry.value;
          if (v is! Map<String, dynamic>) continue;
          final pos = (v['position_ms'] as num?)?.toInt() ?? 0;
          final dur = (v['duration_ms'] as num?)?.toInt() ?? 0;
          final pct = ((v['percent'] as num?)?.toInt() ?? 0).clamp(0, 100);
          final ts = (v['updated_at'] as num?)?.toInt() ?? 0;
          if (dur > 0 && pct > 0) {
            loaded[entry.key] = (
              positionMs: pos.clamp(0, dur),
              durationMs: dur,
              percent: pct,
              updatedAt: ts,
            );
          }
        }
      }
      final posFile = _videoWatchPositionFile();
      if (posFile != null) {
        final posRaw = await _jsonStore.read(posFile);
        if (!mounted) return;
        if (posRaw is Map<String, dynamic>) {
          final id = posRaw['video_id'] as String?;
          final pos = (posRaw['position_ms'] as num?)?.toInt() ?? 0;
          final dur = (posRaw['duration_ms'] as num?)?.toInt() ?? 0;
          final pct = ((posRaw['percent'] as num?)?.toInt() ?? 0).clamp(0, 100);
          final ts = (posRaw['updated_at'] as num?)?.toInt() ?? 0;
          if (id != null && id.isNotEmpty && dur > 0 && pct > 0) {
            final existing = loaded[id];
            if (existing == null || ts >= existing.updatedAt) {
              loaded[id] = (
                positionMs: pos.clamp(0, dur),
                durationMs: dur,
                percent: pct,
                updatedAt: ts,
              );
            }
          }
        }
      }
      if (loaded.isEmpty) return;
      final newest = loaded.entries.toList()
        ..sort((a, b) => b.value.updatedAt.compareTo(a.value.updatedAt));
      _videoWatchProgress = Map.fromEntries(newest.take(500).toList().reversed);
      _videoWatchedPercents.value = {
        for (final entry in _videoWatchProgress.entries)
          entry.key: entry.value.percent,
      };
    } catch (_) {}
  }

  Future<void> _saveVideoWatchProgress() async {
    final file = _videoWatchProgressFile();
    if (file == null) return;
    await _writeJsonFileAtomic(file, {
      for (final e in _videoWatchProgress.entries)
        e.key: {
          'position_ms': e.value.positionMs,
          'duration_ms': e.value.durationMs,
          'percent': e.value.percent,
          'updated_at': e.value.updatedAt,
        },
    });
  }

  Future<void> _saveVideoActivePosition(String videoId) async {
    final file = _videoWatchPositionFile();
    final entry = _videoWatchProgress[videoId];
    if (file == null || entry == null) return;
    await _writeJsonFileAtomic(file, {
      'video_id': videoId,
      'position_ms': entry.positionMs,
      'duration_ms': entry.durationMs,
      'percent': entry.percent,
      'updated_at': entry.updatedAt,
    });
  }

  int? _resumePositionFor(String videoId) {
    final entry = _videoWatchProgress[videoId];
    if (entry == null) return null;
    if (entry.percent >= 97) return 0;
    return entry.positionMs >= 3000 ? entry.positionMs : 0;
  }

  void _recordVideoWatchProgress(
    String videoId,
    int positionMs,
    int durationMs,
    bool ended,
    bool flush,
  ) {
    if (videoId.isEmpty || durationMs <= 0) return;
    final rawPercent = ended
        ? 100
        : ((positionMs * 100) / durationMs).round().clamp(1, 100);
    final prev = _videoWatchProgress.remove(videoId);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    _videoWatchProgress[videoId] = (
      positionMs: ended ? durationMs : positionMs.clamp(0, durationMs),
      durationMs: durationMs,
      percent: rawPercent,
      updatedAt: nowMs,
    );
    final evicted = _videoWatchProgress.length > 500
        ? _videoWatchProgress.keys.first
        : null;
    if (evicted != null) _videoWatchProgress.remove(evicted);
    if (prev == null || prev.percent != rawPercent) {
      final nextPercents = Map<String, int>.of(_videoWatchedPercents.value)
        ..[videoId] = rawPercent;
      if (evicted != null) nextPercents.remove(evicted);
      _videoWatchedPercents.value = nextPercents;
    }
    final switchedVideo =
        _pendingActiveVideoPositionId != null &&
        _pendingActiveVideoPositionId != videoId;
    _pendingActiveVideoPositionId = videoId;
    if (flush || switchedVideo || prev == null) {
      _videoProgressSaveTimer?.cancel();
      _videoProgressSaveTimer = null;
      unawaited(_saveVideoWatchProgress());
      unawaited(_saveVideoActivePosition(videoId));
    } else {
      _videoProgressSaveTimer ??= Timer(const Duration(seconds: 4), () {
        _videoProgressSaveTimer = null;
        final activeId = _pendingActiveVideoPositionId;
        if (activeId != null) {
          unawaited(_saveVideoActivePosition(activeId));
        }
      });
    }
  }

  Future<void> _loadAppSettings() async {
    final file = _appSettingsFile();
    if (file == null) {
      return;
    }
    try {
      final raw = await _jsonStore.read(file);
      if (raw is! Map<String, dynamic>) {
        return;
      }
      final themeStr = raw['theme_mode'] as String?;
      final parsedTheme = switch (themeStr) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      final rawAudioFormat = (raw['audio_format'] as String?)
          ?.trim()
          .toLowerCase();
      final parsedAudioFormat = rawAudioFormat == 'm4a' ? 'm4a' : 'opus';
      final rawNowPlayingOnRight = raw['now_playing_on_right'];
      final rawUnusedDays = (raw['auto_delete_unused_days'] as num?)?.toInt();
      final rawMaxGb = (raw['max_storage_gb'] as num?)?.toInt();
      if (mounted) {
        setState(() {
          _themeMode = parsedTheme;
          _videoAutoplay = raw['video_autoplay'] is bool
              ? raw['video_autoplay'] as bool
              : true;
          _mobileVideoQuality = _normalizeVideoQuality(
            raw['mobile_video_quality'],
          );
          _wifiVideoQuality = _normalizeVideoQuality(raw['wifi_video_quality']);
          final rawSplitWidth = (raw['split_workspace_width'] as num?)
              ?.toDouble();
          if (rawSplitWidth != null && rawSplitWidth.isFinite) {
            _splitWorkspaceWidth = rawSplitWidth.clamp(
              _minSplitPaneWidth,
              _maxSplitWorkspaceWidth,
            );
          }
          final favCountries = raw['favorite_music_countries'];
          if (favCountries is List) {
            _favoriteMusicCountries = favCountries
                .whereType<String>()
                .map((c) => c.trim().toUpperCase())
                .where((c) => c.length == 2)
                .toSet()
                .toList(growable: false);
          }
          final downloadModes = raw['playlist_auto_download'];
          final legacyIds = raw['auto_download_playlist_ids'];
          if (downloadModes is Map<String, dynamic>) {
            for (final entry in downloadModes.entries) {
              final mode = _PlaylistAutoDownload.values
                  .where((mode) => mode.name == entry.value)
                  .firstOrNull;
              if (mode != null && mode != _PlaylistAutoDownload.off) {
                _autoDownloadByPlaylist[entry.key] = mode;
              }
            }
          } else if (legacyIds is List) {
            for (final id in legacyIds.whereType<String>()) {
              _autoDownloadByPlaylist[id] = _PlaylistAutoDownload.always;
            }
          }
          if (rawAudioFormat == 'opus' || rawAudioFormat == 'm4a') {
            _audioFormat = parsedAudioFormat;
          }
          if (rawNowPlayingOnRight is bool) {
            _nowPlayingOnRight = rawNowPlayingOnRight;
            _splitSwapController.value = rawNowPlayingOnRight ? 1.0 : 0.0;
          }
          if (rawUnusedDays != null && rawUnusedDays >= 0) {
            _autoDeleteUnusedDays = rawUnusedDays;
          }
          if (rawMaxGb != null && rawMaxGb >= 0) {
            _maxStorageGb = rawMaxGb;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _writeJsonFileAtomic(File file, Object data) =>
      _jsonStore.write(file, data).catchError((Object _) {});

  Future<void> _deleteFileSerialized(File? file) => file == null
      ? Future<void>.value()
      : _jsonStore.delete(file).catchError((Object _) {});

  Future<void> _saveAppSettings() async {
    final file = _appSettingsFile();
    if (file == null) {
      return;
    }
    await _writeJsonFileAtomic(file, {
      'theme_mode': _themeMode.name,
      'video_autoplay': _videoAutoplay,
      'mobile_video_quality': _mobileVideoQuality,
      'wifi_video_quality': _wifiVideoQuality,
      'audio_format': _audioFormat,
      'playlist_auto_download': _autoDownloadByPlaylist.map(
        (id, mode) => MapEntry(id, mode.name),
      ),
      'now_playing_on_right': _nowPlayingOnRight,
      'auto_delete_unused_days': _autoDeleteUnusedDays,
      'max_storage_gb': _maxStorageGb,
      'split_workspace_width': _splitWorkspaceWidth,
      'favorite_music_countries': _favoriteMusicCountries,
    });
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    if (mounted) {
      setState(() => _themeMode = mode);
    }
    await _saveAppSettings();
  }

  Future<void> _setAudioFormat(String format) async {
    final normalized = format == 'm4a' ? 'm4a' : 'opus';
    if (mounted) {
      setState(() => _audioFormat = normalized);
    }
    await _saveAppSettings();
  }

  Future<void> _setAutoDeleteUnusedDays(int days) async {
    if (mounted) {
      setState(() => _autoDeleteUnusedDays = days);
    }
    await _saveAppSettings();
    if (days > 0) {
      await _runStorageCleanup();
    }
  }

  Future<void> _setMaxStorageGb(int gb) async {
    if (mounted) {
      setState(() => _maxStorageGb = gb);
    }
    await _saveAppSettings();
    if (gb > 0) {
      await _runStorageCleanup();
    }
  }

  File? _playHistoryTimesFile() {
    final dir = _env.effectiveDataDir;
    if (dir.isEmpty) {
      return null;
    }
    return File('$dir${Platform.pathSeparator}play_history_times.json');
  }

  Future<void> _loadPlayHistoryTimes() async {
    final file = _playHistoryTimesFile();
    if (file == null) {
      return;
    }
    try {
      final raw = await _jsonStore.read(file);
      if (raw is! Map) {
        return;
      }
      final loaded = <String, int>{};
      for (final entry in raw.entries) {
        final key = entry.key?.toString() ?? '';
        final val = (entry.value as num?)?.toInt();
        if (key.isNotEmpty && val != null && val > 0) {
          loaded[key] = val;
        }
      }
      _lastPlayedMs = {...loaded, ..._lastPlayedMs};
    } catch (_) {}
  }

  Future<void> _savePlayHistoryTimes() async {
    final file = _playHistoryTimesFile();
    if (file == null) {
      return;
    }
    await _writeJsonFileAtomic(file, _lastPlayedMs);
  }

  File? _pendingHistoryFile() {
    final dir = _env.effectiveDataDir;
    if (dir.isEmpty) {
      return null;
    }
    return File('$dir${Platform.pathSeparator}pending_history.json');
  }

  Future<List<TrackItem>> _readLegacyPendingHistory() async {
    try {
      final file = _pendingHistoryFile();
      if (file == null) return const [];
      final raw = (await _jsonStore.read(file)) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(TrackItem.fromCoreJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  int _totalDownloadedBytes() => _cachedDownloadedBytes;

  String _formatBytesLabel(int bytes) {
    if (bytes <= 0) {
      return '0 MB';
    }
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (bytes >= gb) {
      return '${(bytes / gb).toStringAsFixed(2)} GB';
    }
    return '${(bytes / mb).toStringAsFixed(1)} MB';
  }

  Future<void> _runStorageCleanup() => _storageCleanup.run(
    storageDir: _env.storageDir,
    unusedDays: _autoDeleteUnusedDays,
    maxGb: _maxStorageGb,
    lastPlayed: Map.of(_lastPlayedMs),
  );

  bool _isHistoryPlaylist(PlaylistItem playlist) =>
      playlist.id == _localHistoryPlaylistId;

  PlaylistItem get _historyPlaylist =>
      _rawPlaylists.where(_isHistoryPlaylist).firstOrNull ??
      const PlaylistItem(
        id: _localHistoryPlaylistId,
        remoteTitle: _historyTitle,
        owner: '로컬',
        description: '최근 재생한 음악 기록',
        coverColor: Color(0xFF27272A),
        tracks: [],
      );

  String _displayTitleForPlaylist(PlaylistItem playlist) =>
      _isHistoryPlaylist(playlist)
      ? playlist.remoteTitle
      : _cachedDisplayPlaylistTitle(playlist.remoteTitle);

  void _recordTrackPlayed(TrackItem track) {
    _lastPlayedMs[track.id] = DateTime.now().millisecondsSinceEpoch;
    unawaited(_savePlayHistoryTimes());
    final history = _historyPlaylist;
    if (history.tracks.firstOrNull?.id == track.id) return;
    setState(() {
      _rawPlaylists = [
        history.copyWith(
          tracks: [
            track,
            ...history.tracks.where((item) => item.id != track.id),
          ],
        ),
        ..._rawPlaylists.where((item) => !_isHistoryPlaylist(item)),
      ];
    });
    unawaited(_saveCachedPlaylists());
  }

  void _syncOverlayMounts() {
    final videoMounted =
        _video != null &&
        !_videoFullscreen &&
        !_inSystemPip &&
        (_videoExpanded || _videoSheetController.value > 0.001);
    if (_videoOverlayMounted.value != videoMounted) {
      _videoOverlayMounted.value = videoMounted;
    }
    final musicMounted =
        !videoMounted &&
        (_isNowPlayingOpen || _nowPlayingSheetController.value > 0.001);
    if (_musicOverlayMounted.value != musicMounted) {
      _musicOverlayMounted.value = musicMounted;
    }
  }

  Future<void> _setNowPlayingOnRight(
    bool onRight, {
    bool animate = true,
  }) async {
    final target = onRight ? 1.0 : 0.0;
    if (animate) {
      unawaited(
        _splitSwapController.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      _splitSwapController.value = target;
    }
    if (_nowPlayingOnRight == onRight) {
      return;
    }
    if (mounted) {
      setState(() => _nowPlayingOnRight = onRight);
    }
    await _saveAppSettings();
  }

  File? _playlistsCacheFile() {
    final dir = _env.effectiveDataDir;
    if (dir.isEmpty) {
      return null;
    }
    return File('$dir${Platform.pathSeparator}playlists_cache.json');
  }

  Future<void> _loadCachedPlaylists() async {
    final generation = _sessionGeneration;
    final previous = _rawPlaylists;
    final file = _playlistsCacheFile();
    final loaded = <PlaylistItem>[];
    try {
      if (file != null) {
        final raw = (await _jsonStore.read(file)) as List<dynamic>;
        loaded.addAll(
          raw
              .whereType<Map<String, dynamic>>()
              .map(PlaylistItem.fromCacheJson)
              .where((p) => p.id.isNotEmpty && p.remoteTitle.isNotEmpty),
        );
      }
    } catch (_) {}
    if (!mounted) return;
    final local = loaded.where(_isHistoryPlaylist).firstOrNull;
    final deviceTitle = buildHistoryRemoteTitle(
      sanitizeDeviceName(_env.deviceName),
    );
    final legacy =
        loaded
            .where(
              (p) => p.remoteTitle.toLowerCase() == deviceTitle.toLowerCase(),
            )
            .firstOrNull ??
        loaded
            .where((p) => p.remoteTitle.toLowerCase() == legacyHistoryTitle)
            .firstOrNull;
    final needsMigration = local?.remoteTitle != _historyTitle;
    final tracksById = <String, TrackItem>{};
    if (needsMigration) {
      for (final track in [
        ...(await _readLegacyPendingHistory()).reversed,
        ...?local?.tracks,
        ...?legacy?.tracks,
      ]) {
        if (track.id.isNotEmpty) tracksById.putIfAbsent(track.id, () => track);
      }
    }
    final historyTracks = needsMigration
        ? tracksById.values.toList()
        : local!.tracks;
    if (!mounted ||
        generation != _sessionGeneration ||
        !identical(previous, _rawPlaylists)) {
      return;
    }
    setState(() {
      _rawPlaylists = _applyDownloadedState([
        _historyPlaylist.copyWith(tracks: historyTracks),
        ...loaded.where(
          (p) => !_isHistoryPlaylist(p) && !isHistoryRemoteTitle(p.remoteTitle),
        ),
      ]);
    });
    if (needsMigration &&
        (local != null || legacy != null || historyTracks.isNotEmpty)) {
      unawaited(_saveCachedPlaylists());
    }
  }

  Future<void> _saveCachedPlaylists() async {
    final file = _playlistsCacheFile();
    if (file == null) {
      return;
    }
    final encoded = _rawPlaylists
        .map(
          (p) =>
              p.toCacheJson(includeLocalPlaybackData: !_isHistoryPlaylist(p)),
        )
        .toList(growable: false);
    await _writeJsonFileAtomic(file, encoded);
  }

  List<PlaylistItem> _applyDownloadedState(List<PlaylistItem> playlists) =>
      DownloadIndex(_downloadedTracks).mergePlaylists(playlists);

  File? _accountProfileCacheFile() {
    final dir = _env.effectiveDataDir;
    if (dir.isEmpty) {
      return null;
    }
    return File('$dir${Platform.pathSeparator}account_profile.json');
  }

  Future<void> _loadCachedAccountProfile() async {
    final generation = _sessionGeneration;
    final file = _accountProfileCacheFile();
    if (file == null) {
      return;
    }
    try {
      final raw = await _jsonStore.read(file);
      if (raw is! Map<String, dynamic>) {
        return;
      }
      if (mounted && generation == _sessionGeneration) {
        setState(() {
          _accountName = raw['name'] as String?;
          _accountHandle = raw['handle'] as String?;
          _accountAvatarUrl = raw['avatar_url'] as String?;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveCachedAccountProfile() async {
    final file = _accountProfileCacheFile();
    if (file == null) {
      return;
    }
    await _writeJsonFileAtomic(file, {
      'name': _accountName,
      'handle': _accountHandle,
      'avatar_url': _accountAvatarUrl,
    });
  }

  Future<void> _refreshAccountProfile() async {
    final session = _webSession;
    final gen = _sessionGeneration;
    if (session == null || !widget.core.isNativeLoaded) {
      return;
    }
    try {
      final data = await widget.core.invoke({
        'op': 'account_profile',
        'session': session,
      });
      final profile = (data['profile'] as Map<String, dynamic>?) ?? const {};
      final name = (profile['name'] as String?)?.trim();
      final handle = (profile['handle'] as String?)?.trim();
      final avatar = (profile['avatar_url'] as String?)?.trim();
      if (!mounted || gen != _sessionGeneration || _webSession == null) {
        return;
      }
      setState(() {
        if (name != null && name.isNotEmpty) {
          _accountName = name;
        }
        _accountHandle = (handle != null && handle.isNotEmpty) ? handle : null;
        _accountAvatarUrl = (avatar != null && avatar.isNotEmpty)
            ? avatar
            : null;
      });
      await _saveCachedAccountProfile();
    } catch (_) {}
  }

  void _releaseFirstFrame() {
    if (!_firstFrameDeferred) return;
    _firstFrameDeferred = false;
    WidgetsBinding.instance.allowFirstFrame();
  }

  Future<void> _bootstrap() async {
    try {
      final env = await _adapters.loadEnvironment(
        fallbackVersion: widget.core.coreVersion,
      );
      if (!mounted) return;
      _env = env;
      await _loadAppSettings();
      _videoProgressLoad = _loadVideoWatchProgress();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _initialUiReady = true);
      _releaseFirstFrame();
    }
    if (!mounted) return;
    final env = _env;
    final session = await _adapters.readWebSession();
    if (!mounted) {
      return;
    }
    setState(() {
      _env = env;
      _webSession = session;
    });
    ThumbnailCache.instance.configure(
      cacheDir: env.cacheDir,
      storageDir: env.storageDir,
    );
    await _loadPlayHistoryTimes();
    await _loadCachedPlaylists();
    await _playback.restorePersistedState();
    if (session != null) {
      await _loadCachedAccountProfile();
    }
    unawaited(
      _errorReporter
          .initialize(dataDir: env.effectiveDataDir, appVersion: env.version)
          .then((_) {
            if (mounted) {
              setState(() => _errorLogCount = _errorReporter.logCount);
            }
          }),
    );

    final startupTasks = <Future<void>>[
      _loadPopularMusic(),
      _refreshDownloadedTracks().then((_) => _runStorageCleanup()),
      if (session != null) _refreshAccountProfile(),
      if (session != null) _syncRemotePlaylists(silent: true),
      if (session != null) _loadVideoFeed(_watchHistoryFeed, reset: true),
      if (session != null) _loadAccountPlaylists(reset: true),
    ];
    await Future.wait(startupTasks);
  }

  void _showSnack(String message) {
    _toastTimer?.cancel();
    if (!mounted) {
      return;
    }
    setState(() => _toastMessage = message);
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  final Map<String, String> _displayTitleCache = {};
  final _playlistDurations = Expando<String>();

  String _cachedDisplayPlaylistTitle(String remoteTitle) {
    return _displayTitleCache.putIfAbsent(
      remoteTitle,
      () => widget.core.toDisplayPlaylistTitle(remoteTitle),
    );
  }

  PlaylistItem get _allSongsPlaylist => PlaylistItem(
    id: _allSongsPlaylistId,
    remoteTitle: '저장된 곡.rm',
    owner: '로컬',
    description: '기기에 다운로드된 모든 곡',
    coverColor: replicaAccentColor,
    thumbnail: _downloadedTracks.isNotEmpty
        ? _downloadedTracks.first.thumbnail
        : '',
    tracks: _downloadedTracks,
    isRemote: false,
  );

  (List<PlaylistItem>, ReplicaMusicCoreBridge)? _visiblePlaylistInputs;
  List<PlaylistItem> _filteredPlaylists = const [];

  List<PlaylistItem> get _visiblePlaylists {
    final inputs = (_rawPlaylists, widget.core);
    if (_visiblePlaylistInputs != inputs) {
      _filteredPlaylists = List.unmodifiable(
        _rawPlaylists.where(
          (item) =>
              !_isHistoryPlaylist(item) &&
              widget.core.isReplicaPlaylist(item.remoteTitle),
        ),
      );
      _visiblePlaylistInputs = inputs;
    }
    return _filteredPlaylists;
  }

  PlaylistItem? get _selectedPlaylist {
    if (_selectedPlaylistId == null) {
      return null;
    }
    if (_selectedPlaylistId == _localHistoryPlaylistId) return _historyPlaylist;
    if (_selectedPlaylistId == _allSongsPlaylistId) {
      return _allSongsPlaylist;
    }
    for (final item in _visiblePlaylists) {
      if (item.id == _selectedPlaylistId) {
        return item;
      }
    }
    return null;
  }

  Future<void> _refreshLibrary() async {
    await Future.wait([
      _refreshDownloadedTracks(),
      _loadPopularMusic(refresh: true, pullToRefresh: true),
    ]);
    if (_webSession != null) {
      await _syncRemotePlaylists(silent: false);
    }
  }

  Future<void> _refreshDownloadedTracks() async {
    await _downloadManager.refreshDownloadedTracks();
  }

  Future<void> _syncRemotePlaylists({bool silent = false}) async {
    final session = _webSession;
    final gen = _sessionGeneration;
    if (session == null || _isSyncingPlaylists) {
      return;
    }
    setState(() => _isSyncingPlaylists = true);
    try {
      final data = await widget.core.invoke({
        'op': 'list_playlists',
        'session': session,
      });
      if (!mounted || gen != _sessionGeneration || _webSession == null) {
        return;
      }
      final rawList = (data['playlists'] as List<dynamic>?) ?? const [];
      final parsedRemote = rawList
          .whereType<Map<String, dynamic>>()
          .map(PlaylistItem.fromCoreJson)
          .where((p) => !isHistoryRemoteTitle(p.remoteTitle));

      final existingById = {for (final p in _rawPlaylists) p.id: p};
      final playlistsToPush = <PlaylistItem>[];
      final playlistsToRefresh = <PlaylistItem>[];
      final remote = <PlaylistItem>[];

      for (final parsed in parsedRemote) {
        final existing = existingById[parsed.id];
        if (existing == null) {
          remote.add(parsed);
          continue;
        }

        final localTs = existing.updatedAt;
        final remoteTs = parsed.updatedAt;
        if (existing.hasPendingLocalEdit || localTs > remoteTs) {
          final effectiveTs = localTs > remoteTs
              ? localTs
              : nextPlaylistTimestamp(remoteTs);
          final effectiveTitle = buildVersionedRemoteTitle(
            parsed.remoteTitle,
            effectiveTs,
          );
          final merged = parsed.copyWith(
            remoteTitle: effectiveTitle,
            updatedAt: effectiveTs,
            tracks: existing.tracks,
            thumbnail: existing.thumbnail.isNotEmpty
                ? existing.thumbnail
                : parsed.thumbnail,
            hasPendingLocalEdit: true,
          );
          remote.add(merged);
          playlistsToPush.add(merged);
        } else if (remoteTs > localTs) {
          _loadedRemotePlaylistIds.remove(parsed.id);
          final merged = parsed.copyWith(
            tracks: existing.tracks,
            hasPendingLocalEdit: false,
          );
          remote.add(merged);
          if (_selectedPlaylistId == parsed.id) {
            playlistsToRefresh.add(merged);
          }
        } else {
          final merged = existing.tracks.isNotEmpty
              ? parsed.copyWith(
                  tracks: existing.tracks,
                  thumbnail: existing.thumbnail.isNotEmpty
                      ? existing.thumbnail
                      : parsed.thumbnail,
                  hasPendingLocalEdit: false,
                )
              : parsed;
          if (remoteTs > 0 && existing.tracks.isNotEmpty) {
            _loadedRemotePlaylistIds.add(parsed.id);
          }
          remote.add(merged);
        }
      }

      if (!mounted || gen != _sessionGeneration || _webSession == null) {
        return;
      }
      setState(() {
        _rawPlaylists = _applyDownloadedState([_historyPlaylist, ...remote]);
      });
      await _saveCachedPlaylists();
      for (final pl in playlistsToPush) {
        unawaited(
          _pushLocalPlaylistToRemote(
            pl,
            pl.tracks,
            targetRemoteTitle: pl.remoteTitle,
            targetUpdatedAt: pl.updatedAt,
          ),
        );
      }
      final pushingIds = playlistsToPush.map((playlist) => playlist.id).toSet();
      final refreshing = {
        for (final pl in playlistsToRefresh) pl.id: pl,
        for (final pl in remote)
          if (_autoDownloadByPlaylist.containsKey(pl.id) &&
              !pushingIds.contains(pl.id))
            pl.id: pl,
      };
      for (final pl in refreshing.values) {
        unawaited(_loadPlaylistTracks(pl, forceRefresh: true));
      }
    } catch (e) {
      if (!silent) {
        _showSnack(
          '음악 재생목록 동기화 실패 (오프라인 캐시 유지): ${e.toString().replaceFirst('Exception: ', '')}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncingPlaylists = false);
      }
    }
  }

  Future<void> _loadPlaylistTracks(
    PlaylistItem playlist, {
    bool forceRefresh = false,
    bool pullToRefresh = false,
  }) {
    if (!playlist.isRemote) {
      return Future<void>.value();
    }
    final existing = _inFlightPlaylistLoads[playlist.id];
    if (existing != null && !forceRefresh) {
      return existing;
    }
    final future = _loadPlaylistTracksInternal(
      playlist,
      forceRefresh: forceRefresh,
      pullToRefresh: pullToRefresh,
    );
    _inFlightPlaylistLoads[playlist.id] = future;
    future.whenComplete(() {
      if (identical(_inFlightPlaylistLoads[playlist.id], future)) {
        _inFlightPlaylistLoads.remove(playlist.id);
      }
    });
    return future;
  }

  Future<void> _loadPlaylistTracksInternal(
    PlaylistItem playlist, {
    bool forceRefresh = false,
    bool pullToRefresh = false,
  }) async {
    final gen = _sessionGeneration;

    PlaylistItem? findCurrentPlaylist() {
      for (final p in _rawPlaylists) {
        if (p.id == playlist.id) {
          return p;
        }
      }
      return null;
    }

    final local = findCurrentPlaylist();
    if (local != null &&
        !forceRefresh &&
        !local.hasPendingLocalEdit &&
        _loadedRemotePlaylistIds.contains(playlist.id)) {
      return;
    }
    if (local != null && local.hasPendingLocalEdit && _webSession != null) {
      await _pushLocalPlaylistToRemote(
        local,
        local.tracks,
        targetRemoteTitle: local.remoteTitle,
        targetUpdatedAt: local.updatedAt,
      );
      return;
    }

    if (pullToRefresh) {
      _refreshingPlaylistIds.add(playlist.id);
    }
    _beginPlaylistSync(playlist.id);
    try {
      var remoteTracks = <TrackItem>[];
      PlaylistItem? latestPlaylist;
      await for (final page in _playlistRepository.load(
        playlist.id,
        session: _webSession,
      )) {
        if (!mounted || gen != _sessionGeneration) return;
        latestPlaylist = findCurrentPlaylist();
        if (latestPlaylist == null || latestPlaylist.hasPendingLocalEdit) {
          return;
        }
        remoteTracks = page
            .map(_downloadManager.library.resolve)
            .toList(growable: false);
        setState(() {
          _rawPlaylists = _rawPlaylists
              .map(
                (p) => p.id == playlist.id
                    ? p.copyWith(
                        tracks: remoteTracks,
                        hasPendingLocalEdit: false,
                        thumbnail: remoteTracks.isNotEmpty
                            ? remoteTracks.first.thumbnail
                            : '',
                      )
                    : p,
              )
              .toList(growable: false);
        });
        final listeners = _playlistPageListeners[playlist.id];
        if (listeners != null && listeners.isNotEmpty) {
          for (final listener in List.of(listeners)) {
            listener(remoteTracks);
          }
        }
      }
      _loadedRemotePlaylistIds.add(playlist.id);
      if (latestPlaylist == null) return;
      unawaited(_saveCachedPlaylists());
      _maybeAutoDownload(latestPlaylist, remoteTracks);
    } catch (e) {
      if (playlist.tracks.isEmpty) {
        _showSnack(
          '오프라인 상태이거나 곡 목록을 불러오지 못했습니다: ${e.toString().replaceFirst('Exception: ', '')}',
        );
      }
    } finally {
      if (pullToRefresh) {
        _refreshingPlaylistIds.remove(playlist.id);
      }
      _endPlaylistSync(playlist.id);
    }
  }

  Future<void> _handleAccountAction() async {
    if (_webSession != null) {
      _requests.cancelAll();
      _sessionGeneration += 1;
      _popularMusicByCountry.clear();
      await _adapters.logoutWebSession();
      if (!mounted) {
        return;
      }
      setState(() {
        _webSession = null;
        _homeFeed.reset();
        _subscriptionsFeed.reset();
        _clearChannelFeeds();
        _subscribedChannels = const [];
        _selectedSubscriptionChannel = null;
        _showAllSubscriptions = false;
        _watchHistoryFeed.reset();
        _accountPlaylists.reset();
        _accountPlaylistVideos.reset();
        _selectedAccountPlaylist = null;
        _showWatchHistory = false;
        _accountName = null;
        _accountHandle = null;
        _accountAvatarUrl = null;
        _loadedRemotePlaylistIds.clear();
        _cancelledBulkPlaylists.clear();
        _rawPlaylists = _rawPlaylists
            .where((p) => !p.isRemote)
            .toList(growable: false);
        _selectedPlaylistId = null;
      });
      await _deleteFileSerialized(_accountProfileCacheFile());
      await _saveCachedPlaylists();
      _showSnack('Google 계정 연결을 해제했습니다.');
      return;
    }
    try {
      final session = await _adapters.loginWebSession();
      if (!mounted || session == null) {
        return;
      }
      _requests.cancelAll();
      _sessionGeneration += 1;
      _popularMusicByCountry.clear();
      setState(() {
        _webSession = session;
        _homeFeed.reset();
        _subscriptionsFeed.reset();
        _clearChannelFeeds();
        _subscribedChannels = const [];
        _selectedSubscriptionChannel = null;
        _showAllSubscriptions = false;
        _watchHistoryFeed.reset();
        _accountPlaylists.reset();
        _accountPlaylistVideos.reset();
        _selectedAccountPlaylist = null;
      });
      unawaited(_loadVideoFeed(_watchHistoryFeed, reset: true));
      unawaited(_loadAccountPlaylists(reset: true));
      _showSnack('Google 계정이 연결되었습니다.');
      await _refreshAccountProfile();
      await _syncRemotePlaylists(silent: false);
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _onSearchFocusChanged() {
    if (!mounted) return;
    if (!_searchFocusNode.hasFocus) {
      if (_showSearchSuggestions) {
        setState(() => _showSearchSuggestions = false);
      }
      return;
    }
    final q = _searchController.text.trim();
    if (q.isNotEmpty && _searchSuggestions.isNotEmpty) {
      setState(() => _showSearchSuggestions = true);
    } else if (q.isNotEmpty) {
      _onSearchChanged(q);
    }
  }

  void _onSearchChanged(String raw) {
    final q = raw.trim();
    _searchSuggestTimer?.cancel();
    if (q.isEmpty) {
      _searchSuggestSeq++;
      if (_searchSuggestions.isNotEmpty || _showSearchSuggestions) {
        setState(() {
          _searchSuggestions = const [];
          _showSearchSuggestions = false;
        });
      }
      return;
    }
    final seq = ++_searchSuggestSeq;
    _searchSuggestTimer = Timer(
      const Duration(milliseconds: 160),
      () => unawaited(_fetchSearchSuggestions(q, seq)),
    );
  }

  Future<void> _fetchSearchSuggestions(String query, int seq) async {
    try {
      final data = await widget.core.invoke({
        'op': 'search_suggestions',
        'query': query,
      });
      if (!mounted ||
          seq != _searchSuggestSeq ||
          _searchController.text.trim() != query ||
          !_searchFocusNode.hasFocus) {
        return;
      }
      final items = (data['suggestions'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .take(10)
          .toList(growable: false);
      setState(() {
        _searchSuggestions = items;
        _showSearchSuggestions = items.isNotEmpty;
      });
    } catch (_) {}
  }

  void _fillSearchSuggestion(String suggestion) {
    _searchController.value = TextEditingValue(
      text: suggestion,
      selection: TextSelection.collapsed(offset: suggestion.length),
    );
    _searchFocusNode.requestFocus();
    _onSearchChanged(suggestion);
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    _searchSuggestTimer?.cancel();
    _searchSuggestSeq++;
    if (_searchController.text != trimmed) {
      _searchController.value = TextEditingValue(
        text: trimmed,
        selection: TextSelection.collapsed(offset: trimmed.length),
      );
    }
    if (_showSearchSuggestions || _searchSuggestions.isNotEmpty) {
      setState(() {
        _showSearchSuggestions = false;
        _searchSuggestions = const [];
      });
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final repeated = trimmed == _searchQuery;
    if (repeated && _searchFeed.loading) return;
    _searchQuery = trimmed;
    await _loadVideoFeed(
      _searchFeed,
      reset: true,
      pullToRefresh: repeated && _searchFeed.results.isNotEmpty,
    );
  }

  void _clearSearch() {
    _searchSuggestTimer?.cancel();
    _searchSuggestSeq++;
    _requests.cancel(_searchFeed);
    _searchController.clear();
    _searchQuery = null;
    setState(() {
      _searchSuggestions = const [];
      _showSearchSuggestions = false;
      _searchFeed.reset();
    });
  }

  void _maybeLoadMoreVideos(_VideoFeed feed) {
    if (feed.subscriptionUrl != null && !identical(feed, _activeChannelFeed)) {
      return;
    }
    if (_tabIndex !=
            (identical(feed, _watchHistoryFeed) ||
                    identical(feed, _accountPlaylistVideos)
                ? 0
                : identical(feed, _subscriptionsFeed) ||
                      feed.subscriptionUrl != null
                ? 4
                : identical(feed, _homeFeed)
                ? 3
                : 2) ||
        !feed.scroll.hasClients ||
        !feed.scroll.position.hasContentDimensions ||
        feed.scroll.position.extentAfter >
            feed.scroll.position.viewportDimension ||
        feed.loading ||
        feed.error != null ||
        feed.continuation == null) {
      return;
    }
    unawaited(_loadVideoFeed(feed));
  }

  Future<void> _ensureChannelAvatar(String? url) async {
    final target = url?.trim();
    if (target == null ||
        target.isEmpty ||
        _channelAvatars[target]?.value != null ||
        !_pendingChannelAvatars.add(target)) {
      return;
    }
    _queuedChannelAvatars.add(target);
    _drainChannelAvatarQueue();
  }

  void _drainChannelAvatarQueue() {
    while (_activeChannelAvatarRequests < _maxConcurrentChannelAvatarRequests &&
        _queuedChannelAvatars.isNotEmpty) {
      final target = _queuedChannelAvatars.removeAt(0);
      _activeChannelAvatarRequests++;
      unawaited(_fetchChannelAvatar(target));
    }
  }

  Future<void> _fetchChannelAvatar(String target) async {
    try {
      final data = await widget.core.invoke({
        'op': 'video_channel',
        'url': target,
      });
      final avatar = (data['avatar'] as String?)?.trim() ?? '';
      if (!mounted) return;
      _channelAvatars
              .putIfAbsent(target, () => ValueNotifier<String?>(null))
              .value =
          avatar;
    } catch (_) {
    } finally {
      _pendingChannelAvatars.remove(target);
      _activeChannelAvatarRequests--;
      if (mounted) _drainChannelAvatarQueue();
    }
  }

  Future<void> _loadVideoFeed(
    _VideoFeed feed, {
    bool reset = false,
    bool refresh = false,
    bool pullToRefresh = false,
  }) async {
    final home = identical(feed, _homeFeed);
    final subscriptions = identical(feed, _subscriptionsFeed);
    final subChannel = feed.subscriptionUrl != null;
    final history = identical(feed, _watchHistoryFeed);
    final accountPlaylist = identical(feed, _accountPlaylistVideos);
    final query = _searchQuery;
    if ((history || accountPlaylist || subscriptions) && _webSession == null) {
      return;
    }
    if (accountPlaylist && _selectedAccountPlaylist == null) return;
    if (subChannel && !identical(feed, _activeChannelFeed)) return;
    if (!home &&
        !subscriptions &&
        !subChannel &&
        !history &&
        !accountPlaylist &&
        query == null) {
      return;
    }
    if (!reset && (feed.loading || feed.continuation == null)) return;
    setState(() {
      if (reset) feed.reset(keepResults: pullToRefresh);
      feed.requested = true;
      feed.loading = true;
      feed.refreshing = pullToRefresh;
      feed.error = null;
    });
    if (reset && !pullToRefresh && feed.scroll.hasClients) {
      feed.scroll.jumpTo(0);
    }
    final generation = feed.generation;
    final cursor = feed.continuation;
    try {
      final data = await _requests.run(feed, {
        'op': accountPlaylist
            ? 'account_playlist_videos'
            : subChannel
            ? 'channel_latest_videos'
            : subscriptions
            ? 'subscriptions'
            : history
            ? 'watch_history'
            : home
            ? 'home_feed'
            : 'search',
        if (accountPlaylist) 'url': _selectedAccountPlaylist!.url,
        if (subChannel) 'url': feed.subscriptionUrl,
        if (!home &&
            !subscriptions &&
            !subChannel &&
            !history &&
            !accountPlaylist)
          'query': query,
        'continuation': ?cursor,
        if (refresh) 'refresh': true,
        if (_webSession != null) 'session': _webSession,
      });
      if (!mounted || feed.generation != generation) return;
      final items = (data['tracks'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(TrackItem.fromCoreJson);
      List<TrackItem>? appended;
      final List<TrackItem>? nextResults;
      if (reset) {
        final seen = <String>{};
        final fresh = <TrackItem>[];
        for (final track in items) {
          if (track.id.isEmpty || !seen.add(track.id)) continue;
          final cached = _downloadManager.library[track.id];
          fresh.add(
            cached == null
                ? track
                : track.copyWith(
                    filePath: cached.filePath,
                    bytes: cached.bytes,
                    isDownloaded: true,
                  ),
          );
        }
        nextResults = List<TrackItem>.unmodifiable(fresh);
      } else {
        final existingIds = feed.resultIds;
        final batchSeen = <String>{};
        final added = <TrackItem>[];
        for (final track in items) {
          if (track.id.isEmpty ||
              existingIds.contains(track.id) ||
              !batchSeen.add(track.id)) {
            continue;
          }
          final cached = _downloadManager.library[track.id];
          added.add(
            cached == null
                ? track
                : track.copyWith(
                    filePath: cached.filePath,
                    bytes: cached.bytes,
                    isDownloaded: true,
                  ),
          );
        }
        appended = added;
        nextResults = null;
      }
      final parsedChannels = subscriptions
          ? (data['channels'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .map(
                  (c) => (
                    id: (c['id'] as String?) ?? '',
                    title: (c['title'] as String?) ?? '',
                    url: (c['url'] as String?) ?? '',
                    avatar: (c['avatar'] as String?) ?? '',
                    isLive: c['is_live'] == true,
                  ),
                )
                .where((c) => c.id.isNotEmpty && c.title.isNotEmpty)
                .toList(growable: false)
          : null;
      final baseCount = reset ? 0 : feed.results.length;
      final parsedShortsShelves = home
          ? (data['shorts_shelves'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .map((shelf) {
                  final rawItems =
                      (shelf['items'] as List<dynamic>? ?? const [])
                          .whereType<Map<String, dynamic>>()
                          .map(TrackItem.fromCoreJson)
                          .where((t) => t.id.isNotEmpty)
                          .toList(growable: false);
                  final idx =
                      baseCount +
                      ((shelf['insert_index'] as num?)?.toInt() ?? 0);
                  final title = (shelf['title'] as String?)?.trim();
                  return (
                    insertIndex: idx,
                    title: (title == null || title.isEmpty) ? 'Shorts' : title,
                    items: rawItems,
                  );
                })
                .where((s) => s.items.isNotEmpty)
                .toList(growable: false)
          : const <({int insertIndex, String title, List<TrackItem> items})>[];
      setState(() {
        if (nextResults != null) {
          feed.results = nextResults;
        } else if (appended != null) {
          feed.appendUnique(appended);
        }
        if (home) {
          if (reset) {
            feed.shortsShelves = parsedShortsShelves;
          } else if (parsedShortsShelves.isNotEmpty) {
            feed.shortsShelves = [
              ...feed.shortsShelves,
              ...parsedShortsShelves,
            ];
          }
        }
        if (subChannel && reset) feed.loadedAt = DateTime.now();
        if (parsedChannels != null &&
            (reset ||
                _subscribedChannels.isEmpty ||
                parsedChannels.isNotEmpty)) {
          _subscribedChannels = parsedChannels;
        }
        final next = data['continuation'] as String?;
        feed.continuation =
            next != null && next.isNotEmpty && feed.seenCursors.add(next)
            ? next
            : null;
        feed.emptyMessage =
            data['empty_message'] as String? ?? feed.emptyMessage;
      });
    } catch (_) {
      if (mounted && feed.generation == generation) {
        setState(() => feed.error = '영상을 불러오지 못했습니다.');
      }
    } finally {
      if (mounted && feed.generation == generation) {
        setState(() {
          feed.loading = false;
          feed.refreshing = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || feed.generation != generation) return;
          _maybeLoadMoreVideos(feed);
        });
      }
    }
  }

  Future<void> _downloadAndPlay(
    TrackItem track, {
    List<TrackItem>? queue,
  }) async {
    await _playback.playTrack(track, queue: queue);
  }

  void _onTrackRowTap(TrackItem track, {required List<TrackItem> queue}) {
    unawaited(_downloadAndPlay(track, queue: queue));
  }

  Future<void> _openVideo(
    TrackItem track, {
    VideoPlaylistQueue? playlistQueue,
    bool expandWindow = true,
  }) async {
    if (!_adapters.supportsInlineVideo) {
      _showSnack('영상 스트리밍은 Android에서 지원합니다.');
      return;
    }
    if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(track.id)) {
      _showSnack('올바른 YouTube 영상 ID가 필요합니다.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _videoPlaylistQueue = playlistQueue;

    if (_video?.track.id != track.id) {
      final autoplay = _videoAutoplay;
      _detachVideoMediaListeners();
      _video?.dispose();
      late final VideoWatchSession video;
      video = VideoWatchSession(
        widget.core,
        track,
        autoplay: autoplay,
        alwaysNotifyEnded: playlistQueue != null,
        wifiQuality: _wifiVideoQuality,
        mobileQuality: _mobileVideoQuality,
        preparePlayback: () async {
          final onWifi = await _adapters.isWifiConnected();
          await _videoProgressLoad;
          return (
            onWifi ? _wifiVideoQuality : _mobileVideoQuality,
            _resumePositionFor(track.id),
          );
        },
        onProgressChanged: _recordVideoWatchProgress,
        onAutoplayChanged: (value) {
          _videoAutoplay = value;
          unawaited(_saveAppSettings());
        },
        onEnded: () {
          if (!mounted || !identical(_video, video)) return;
          final queue = _videoPlaylistQueue;
          if (queue != null) {
            final nextIdx = queue.nextIndex;
            if (nextIdx != null) {
              unawaited(_openPlaylistQueueIndex(nextIdx, expandWindow: false));
              return;
            }
          }
          if (!video.autoplay) return;
          final next = video.related.firstOrNull;
          if (next != null) {
            unawaited(_openVideo(next.track, expandWindow: false));
          }
        },
        onPlaying: () {
          if (!mounted || !identical(_video, video)) return;
          unawaited(_playback.pauseForVideo());
          _syncVideoMediaSession(video);
        },
      );
      void onVideoMediaChanged() {
        if (!mounted || !identical(_video, video)) return;
        if (video.playing ||
            widget.audioServiceHandler?.hasExternalSession == true) {
          _syncVideoMediaSession(video);
        }
      }

      _videoMediaListener = onVideoMediaChanged;
      video.controlsChanges.addListener(onVideoMediaChanged);
      video.contentChanges.addListener(onVideoMediaChanged);
      _video = video;
      unawaited(_playback.pauseForVideo());
      video.load();
    } else {
      _video!.alwaysNotifyEnded = playlistQueue != null;
      unawaited(_playback.pauseForVideo());
      if (!_video!.playing) unawaited(_video!.togglePlayback());
    }
    if (expandWindow) {
      _openVideoWindow();
    } else {
      setState(() {});
      _syncOverlayMounts();
    }
  }

  Future<void> _openAccountPlaylistVideo(
    AccountPlaylist playlist,
    List<TrackItem> tracks,
    int index,
  ) async {
    if (index < 0 || index >= tracks.length) return;
    final queue = VideoPlaylistQueue(
      id: playlist.id,
      title: playlist.title,
      subtitle: playlist.subtitle,
      tracks: List<TrackItem>.unmodifiable(tracks),
      currentIndex: index,
    );
    await _openVideo(tracks[index], playlistQueue: queue);
  }

  Future<void> _openPlaylistQueueIndex(
    int index, {
    bool expandWindow = true,
  }) async {
    final queue = _videoPlaylistQueue;
    if (queue == null || index < 0 || index >= queue.tracks.length) return;
    final updated = queue.copyWith(currentIndex: index);
    await _openVideo(
      updated.tracks[index],
      playlistQueue: updated,
      expandWindow: expandWindow,
    );
  }

  void _toggleVideoPlaylistRepeat() {
    final queue = _videoPlaylistQueue;
    if (queue == null) return;
    setState(() {
      _videoPlaylistQueue = queue.copyWith(repeat: !queue.repeat);
    });
  }

  void _toggleVideoPlaylistShuffle() {
    final queue = _videoPlaylistQueue;
    if (queue == null || queue.tracks.length <= 1) return;
    final nextShuffle = !queue.shuffle;
    final current = queue.tracks[queue.currentIndex];
    final rest = [
      for (var i = 0; i < queue.tracks.length; i++)
        if (i != queue.currentIndex) queue.tracks[i],
    ];
    if (nextShuffle) {
      rest.shuffle();
    }
    final reordered = [current, ...rest];
    setState(() {
      _videoPlaylistQueue = queue.copyWith(
        tracks: List<TrackItem>.unmodifiable(reordered),
        currentIndex: 0,
        shuffle: nextShuffle,
      );
    });
  }

  void _openVideoWindow() {
    _closeNowPlayingSheet();
    _pipDismissController.value = 0.0;
    _splitTransitionToVideo = true;
    setState(() {
      _preferredMedia = _MediaWindow.video;
      _videoExpanded = true;
    });
    _syncOverlayMounts();
    unawaited(
      _splitMediaController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
    unawaited(
      _videoSheetController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _minimizeVideoWindow() {
    if (_videoFullscreen) _setVideoFullscreen(false);
    _pipDismissController.value = 0.0;
    _splitTransitionToVideo = false;
    setState(() {
      _videoExpanded = false;
      _preferredMedia = _MediaWindow.music;
    });
    _syncOverlayMounts();
    unawaited(
      _splitMediaController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
    unawaited(
      _videoSheetController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _onVideoDragMinimizeUpdate(double dragDy) {
    final h = MediaQuery.sizeOf(context).height;
    if (h <= 0) return;
    _videoSheetController.value = (1.0 - dragDy / h).clamp(0.0, 1.0);
  }

  void _onVideoDragMinimizeEnd(double velocity) {
    if (_videoSheetController.value < 0.93 || velocity > 280) {
      _minimizeVideoWindow();
    } else {
      unawaited(
        _videoSheetController.animateTo(
          1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  VoidCallback? _videoMediaListener;
  VideoWatchSession? _attachedMediaVideo;
  Object? _lastPublishedVideoMediaItem;
  Object? _lastPublishedVideoTransport;

  void _detachVideoMediaListeners() {
    final listener = _videoMediaListener;
    final video = _video;
    if (listener != null && video != null) {
      video.controlsChanges.removeListener(listener);
      video.contentChanges.removeListener(listener);
    }
    _videoMediaListener = null;
    _attachedMediaVideo = null;
    _lastPublishedVideoMediaItem = null;
    _lastPublishedVideoTransport = null;
  }

  void _syncVideoMediaSession(VideoWatchSession video) {
    final handler = widget.audioServiceHandler;
    if (handler == null || !identical(_video, video)) return;
    final queue = _videoPlaylistQueue;
    final hasQueueControls =
        (queue != null && queue.tracks.length > 1) || video.related.isNotEmpty;
    final needsAttach =
        !identical(_attachedMediaVideo, video) || !handler.hasExternalSession;
    if (needsAttach) {
      _attachedMediaVideo = video;
      handler.attachExternalSession(
        onPlay: () async {
          if (!mounted || !identical(_video, video)) return;
          await _playback.pauseForVideo();
          await video.play();
        },
        onPause: () async {
          if (!mounted || !identical(_video, video)) return;
          await video.pause();
        },
        onStop: () async {
          if (!mounted || !identical(_video, video)) return;
          _closeVideo();
        },
        onSeek: (pos) async {
          if (!mounted || !identical(_video, video)) return;
          await video.seekTo(pos.inMilliseconds);
        },
        onSkipNext: () async {
          if (!mounted || !identical(_video, video)) return;
          final currentQueue = _videoPlaylistQueue;
          final nextIdx = currentQueue?.nextIndex;
          if (nextIdx != null) {
            await _openPlaylistQueueIndex(nextIdx, expandWindow: false);
            return;
          }
          final next = video.related.firstOrNull;
          if (next != null) {
            await _openVideo(next.track, expandWindow: false);
          }
        },
        onSkipPrevious: () async {
          if (!mounted || !identical(_video, video)) return;
          if (video.positionMs > ReplicaPlaybackController.restartThresholdMs) {
            await video.seekTo(0);
            return;
          }
          final currentQueue = _videoPlaylistQueue;
          final prevIdx =
              currentQueue == null || currentQueue.tracks.length <= 1
              ? null
              : currentQueue.currentIndex > 0
              ? currentQueue.currentIndex - 1
              : (currentQueue.repeat ? currentQueue.tracks.length - 1 : null);
          if (prevIdx != null) {
            await _openPlaylistQueueIndex(prevIdx, expandWindow: false);
          } else {
            await video.seekTo(0);
          }
        },
      );
    }
    final mediaKey = (
      video.track.id,
      video.displayTitle,
      video.displayChannel,
      video.track.thumbnail,
      video.durationMs,
    );
    if (needsAttach || _lastPublishedVideoMediaItem != mediaKey) {
      _lastPublishedVideoMediaItem = mediaKey;
      handler.updateNowPlaying(
        track: TrackItem(
          id: video.track.id,
          title: video.displayTitle,
          artist: video.displayChannel,
          duration: video.track.duration,
          coverColor: video.track.coverColor,
          thumbnail: video.track.thumbnail,
        ),
        durationMs: video.durationMs,
      );
    }
    final transportKey = (
      video.playing,
      video.buffering,
      video.positionMs,
      hasQueueControls,
    );
    if (needsAttach || _lastPublishedVideoTransport != transportKey) {
      _lastPublishedVideoTransport = transportKey;
      handler.updateTransportState(
        playing: video.playing,
        loading: video.buffering,
        positionMs: video.positionMs,
        hasQueueControls: hasQueueControls,
      );
    }
  }

  void _closeVideo() {
    final video = _video;
    if (video == null) return;
    if (_videoProgressSaveTimer != null) {
      _videoProgressSaveTimer?.cancel();
      _videoProgressSaveTimer = null;
      unawaited(_saveVideoWatchProgress());
    }
    if (_videoFullscreen) _setVideoFullscreen(false);
    _detachVideoMediaListeners();
    video.dispose();
    final handler = widget.audioServiceHandler;
    if (handler != null && handler.hasExternalSession) {
      handler.detachExternalSession();
      if (_playback.snapshot.value != null) {
        _playback.syncMediaSession();
      } else {
        unawaited(handler.stop());
      }
    }
    _videoSheetController.value = 0.0;
    _splitMediaController.value = 0.0;
    _splitTransitionToVideo = false;
    _mediaSwapController.value = _defaultVideoOnLeft ? 0.0 : 1.0;
    _pipDismissController.value = 0.0;
    setState(() {
      _video = null;
      _videoPlaylistQueue = null;
      _videoExpanded = false;
      _preferredMedia = _MediaWindow.music;
      _videoOnLeft = _defaultVideoOnLeft;
      _pipSize.reset();
    });
    _syncOverlayMounts();
  }

  void _setVideoFullscreen(bool enabled) {
    if (_videoFullscreen == enabled) return;
    final aspect = _video?.videoSurface.value.$2 ?? (16 / 9);
    final portrait = enabled && aspect <= 1.0;
    setState(() => _videoFullscreen = enabled);
    _syncOverlayMounts();
    unawaited(
      _videoAction(
        () => _adapters.setVideoFullscreen(enabled, portrait: portrait),
      ),
    );
  }

  Future<void> _videoAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) _showSnack('영상 작업을 완료하지 못했습니다.');
    }
  }

  Future<void> _showSaveVideo(VideoWatchSession video) async {
    final generation = _sessionGeneration;
    if (_webSession == null) {
      _showSnack('YouTube 로그인 후 재생목록에 저장할 수 있습니다.');
      return;
    }
    if (_saveVideoSheetOpen) return;
    _saveVideoSheetOpen = true;
    try {
      final selected = await _showPaneWindow<Set<String>>(
        fromNowPlaying: true,
        builder: (windowContext) => _SaveVideoWindow(
          loadTargets: () async {
            final data = await widget.core.invoke({
              'op': 'video_playlist_targets',
              'video_id': video.track.id,
              'session': _webSession,
            });
            if (!mounted ||
                !identical(_video, video) ||
                generation != _sessionGeneration) {
              return null;
            }
            return VideoWatchSession.rows(data['playlists']).toList();
          },
        ),
      );
      if (selected == null ||
          selected.isEmpty ||
          !mounted ||
          !identical(_video, video) ||
          _webSession == null ||
          generation != _sessionGeneration) {
        return;
      }
      for (final playlistId in selected) {
        if (generation != _sessionGeneration) return;
        await widget.core.invoke({
          'op': 'add_to_playlist',
          'playlist_id': playlistId,
          'video_id': video.track.id,
          'session': _webSession,
        });
      }
      if (mounted) _showSnack('재생목록에 저장했습니다.');
    } catch (_) {
      if (mounted) _showSnack('재생목록에 저장하지 못했습니다.');
    } finally {
      _saveVideoSheetOpen = false;
    }
  }

  List<_TabStackEntry> _channelStackFor(int tab) =>
      _channelStacks[tab] ?? const [];

  void _openChannelPage(
    String url,
    String title,
    String? avatar, {
    int? tabIndex,
  }) {
    if (!url.startsWith('/')) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final targetTab = tabIndex ?? _tabIndex;
    setState(() {
      final list = _channelStacks.putIfAbsent(targetTab, () => []);
      list.add(_ChannelStackEntry(url: url, title: title, avatar: avatar));
    });
  }

  void _openTabPlaylist(AccountPlaylist playlist, {required int tabIndex}) {
    FocusManager.instance.primaryFocus?.unfocus();
    final entry = _PlaylistStackEntry(playlist: playlist);
    entry.feed.scroll.addListener(() {
      final pos = entry.feed.scroll;
      if (pos.hasClients &&
          pos.position.hasContentDimensions &&
          pos.position.extentAfter <
              (pos.position.viewportDimension * 0.85).clamp(220.0, 960.0) &&
          !entry.feed.loading &&
          entry.feed.continuation != null) {
        unawaited(_loadTabPlaylistFeed(entry));
      }
    });
    setState(() {
      final list = _channelStacks.putIfAbsent(tabIndex, () => []);
      list.add(entry);
    });
    unawaited(_loadTabPlaylistFeed(entry, reset: true));
  }

  Future<void> _loadTabPlaylistFeed(
    _PlaylistStackEntry entry, {
    bool reset = false,
    bool pullToRefresh = false,
  }) async {
    final feed = entry.feed;
    if (!reset && (feed.loading || feed.continuation == null)) return;
    setState(() {
      if (reset) feed.reset(keepResults: pullToRefresh);
      feed.requested = true;
      feed.loading = true;
      feed.refreshing = pullToRefresh;
      feed.error = null;
    });
    if (reset && !pullToRefresh && feed.scroll.hasClients) {
      feed.scroll.jumpTo(0);
    }
    final generation = feed.generation;
    final cursor = feed.continuation;
    try {
      final data = await widget.core.invoke({
        'op': 'music_playlist_tracks',
        'url': entry.playlist.url,
        'continuation': ?cursor,
        if (_webSession != null) 'session': _webSession,
      });
      if (!mounted || feed.generation != generation) return;
      final items = (data['tracks'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(TrackItem.fromCoreJson);
      List<TrackItem>? appended;
      final List<TrackItem>? nextResults;
      if (reset) {
        final seen = <String>{};
        final fresh = <TrackItem>[];
        for (final track in items) {
          if (track.id.isEmpty || !seen.add(track.id)) continue;
          final cached = _downloadManager.library[track.id];
          fresh.add(
            cached == null
                ? track
                : track.copyWith(
                    filePath: cached.filePath,
                    bytes: cached.bytes,
                    isDownloaded: true,
                  ),
          );
        }
        nextResults = List<TrackItem>.unmodifiable(fresh);
      } else {
        final existingIds = feed.resultIds;
        final batchSeen = <String>{};
        final added = <TrackItem>[];
        for (final track in items) {
          if (track.id.isEmpty ||
              existingIds.contains(track.id) ||
              !batchSeen.add(track.id)) {
            continue;
          }
          final cached = _downloadManager.library[track.id];
          added.add(
            cached == null
                ? track
                : track.copyWith(
                    filePath: cached.filePath,
                    bytes: cached.bytes,
                    isDownloaded: true,
                  ),
          );
        }
        appended = added;
        nextResults = null;
      }
      setState(() {
        if (nextResults != null) {
          feed.results = nextResults;
        } else if (appended != null) {
          feed.appendUnique(appended);
        }
        final next = data['continuation'] as String?;
        feed.continuation =
            next != null && next.isNotEmpty && feed.seenCursors.add(next)
            ? next
            : null;
        feed.emptyMessage =
            data['empty_message'] as String? ?? feed.emptyMessage;
      });
    } catch (_) {
      if (mounted && feed.generation == generation) {
        setState(() => feed.error = '영상을 불러오지 못했습니다.');
      }
    } finally {
      if (mounted && feed.generation == generation) {
        setState(() {
          feed.loading = false;
          feed.refreshing = false;
        });
      }
    }
  }

  Future<void> _openChannelForTrack(
    TrackItem track,
    String? channelAvatar,
  ) async {
    final directUrl = track.channelUrl;
    if (directUrl != null && directUrl.startsWith('/')) {
      _openChannelPage(directUrl, track.artist, channelAvatar);
      return;
    }
    final cached = _resolvedTrackChannels[track.id];
    if (cached != null) {
      _openChannelPage(
        cached.url,
        cached.title,
        cached.avatar ?? channelAvatar,
      );
      return;
    }
    if (track.id.isEmpty) return;
    final targetTab = _tabIndex;
    final stack = _channelStacks.putIfAbsent(targetTab, () => []);
    if (stack.lastOrNull case _PendingChannelEntry(:final videoId)
        when videoId == track.id) {
      return;
    }
    final pending = _PendingChannelEntry(track.id, track.artist, channelAvatar);
    setState(() => stack.add(pending));
    bool active() =>
        mounted &&
        _tabIndex == targetTab &&
        identical(stack.lastOrNull, pending);
    try {
      final data = await widget.core.invoke({
        'op': 'video_details',
        'video_id': track.id,
      });
      if (!active()) return;
      final rawUrl = (data['channel_url'] as String?)?.trim() ?? '';
      final rawId = (data['channel_id'] as String?)?.trim() ?? '';
      final resolvedUrl = rawUrl.startsWith('/')
          ? rawUrl
          : rawId.isNotEmpty
          ? '/channel/$rawId'
          : '';
      if (resolvedUrl.isEmpty) {
        _showSnack('채널 정보를 찾을 수 없습니다.');
        return;
      }
      final resolvedTitle =
          (data['channel_title'] as String?)?.trim().isNotEmpty == true
          ? (data['channel_title'] as String).trim()
          : track.artist;
      final rawAvatar = (data['avatar'] as String?)?.trim();
      final resolvedAvatar = rawAvatar != null && rawAvatar.isNotEmpty
          ? rawAvatar
          : channelAvatar;
      _resolvedTrackChannels[track.id] = (
        url: resolvedUrl,
        title: resolvedTitle,
        avatar: resolvedAvatar,
      );
      if (resolvedAvatar != null && resolvedAvatar.isNotEmpty) {
        _channelAvatars
                .putIfAbsent(resolvedUrl, () => ValueNotifier<String?>(null))
                .value =
            resolvedAvatar;
      }
      setState(
        () => stack[stack.length - 1] = _ChannelStackEntry(
          url: resolvedUrl,
          title: resolvedTitle,
          avatar: resolvedAvatar,
        ),
      );
    } catch (_) {
      if (active()) _showSnack('채널 정보를 불러오지 못했습니다.');
    } finally {
      if (mounted && stack.contains(pending)) {
        setState(() => stack.remove(pending));
      }
    }
  }

  Future<void> _toggleSubscriptionForChannel(String channelId) async {
    if (_webSession == null ||
        channelId.isEmpty ||
        !_updatingSubscriptionChannelIds.add(channelId)) {
      return;
    }
    final currentlySubscribed = !_unsubscribedChannelIds.contains(channelId);
    setState(() {});
    try {
      await widget.core.invoke({
        'op': 'subscribe_video_channel',
        'channel_id': channelId,
        'subscribe': !currentlySubscribed,
        'session': _webSession,
      });
      if (!mounted) return;
      setState(() {
        if (currentlySubscribed) {
          _unsubscribedChannelIds.add(channelId);
        } else {
          _unsubscribedChannelIds.remove(channelId);
        }
      });
    } catch (_) {
      if (mounted) _showSnack('구독 상태를 변경하지 못했습니다.');
    } finally {
      _updatingSubscriptionChannelIds.remove(channelId);
      if (mounted) setState(() {});
    }
  }

  void _popChannel(int tab) {
    final list = _channelStacks[tab];
    if (list == null || list.isEmpty) return;
    final removed = list.last;
    setState(list.removeLast);
    if (removed is _PlaylistStackEntry) removed.feed.scroll.dispose();
  }

  void _clearChannelStack(int tab) {
    final list = _channelStacks[tab];
    if (list == null || list.isEmpty) return;
    final oldEntries = List<_TabStackEntry>.of(list);
    setState(list.clear);
    for (final entry in oldEntries) {
      if (entry is _PlaylistStackEntry) entry.feed.scroll.dispose();
    }
  }

  List<Page<void>> _channelStackPages(BuildContext context, int tabIndex) {
    final stack = _channelStackFor(tabIndex);
    return [
      for (final (i, entry) in stack.indexed)
        switch (entry) {
          _PendingChannelEntry() => MaterialPage<void>(
            key: ObjectKey(entry),
            child: Material(
              key: const Key('channel-page-loading'),
              color: Theme.of(context).scaffoldBackgroundColor,
              child: SafeArea(
                bottom: false,
                child: ReplicaFloatingBackOverlay(
                  buttonKey: const Key('channel-page-back'),
                  tooltip: '뒤로',
                  onBack: () => _popChannel(tabIndex),
                  child: const Center(
                    child: CircularProgressIndicator(color: replicaAccentColor),
                  ),
                ),
              ),
            ),
          ),
          _ChannelStackEntry() => MaterialPage<void>(
            key: ValueKey('tab-$tabIndex-channel-$i-${entry.url}'),
            child: ChannelPage(
              core: widget.core,
              url: entry.url,
              initialTitle: entry.title,
              initialAvatar: entry.avatar,
              webSession: _webSession,
              bottomPadding: _dockBottomPadding(context),
              onBack: () => _popChannel(tabIndex),
              onSelectVideo: _openVideo,
              onVideoMenu: (anchorContext, track, queue) => unawaited(
                _openTrackContextMenu(
                  anchorContext,
                  track,
                  queue: queue,
                  fromSearch: true,
                ),
              ),
              onSelectPlaylist: (playlist) =>
                  _openTabPlaylist(playlist, tabIndex: tabIndex),
              onPlaylistMenu: (anchorContext, playlist) =>
                  unawaited(_openPlaylistCardMenu(anchorContext, playlist)),
              onSelectChannel: (url, title, avatar) =>
                  _openChannelPage(url, title, avatar, tabIndex: tabIndex),
              onOpenUrl: (url) => unawaited(_adapters.openExternalUrl(url)),
              onShowDialog: (builder) =>
                  _showPaneWindow<void>(builder: builder),
            ),
          ),
          _PlaylistStackEntry() => MaterialPage<void>(
            key: ValueKey('tab-$tabIndex-playlist-$i-${entry.playlist.id}'),
            child: _buildSettingsWindow(
              context,
              _buildAccountPlaylistPage(
                context,
                entry.playlist,
                feedOverride: entry.feed,
                onBackOverride: () => _popChannel(tabIndex),
                onRefreshOverride: () => _loadTabPlaylistFeed(
                  entry,
                  reset: true,
                  pullToRefresh: true,
                ),
                onRetryOverride: () => _loadTabPlaylistFeed(
                  entry,
                  reset: entry.feed.results.isEmpty,
                ),
              ),
            ),
          ),
        },
    ];
  }

  Future<List<TrackItem>> _fetchPlaylistMenuTracks(
    AccountPlaylist playlist, {
    required bool useAccountPlaylistOp,
  }) async {
    final data = await widget.core.invoke({
      'op': useAccountPlaylistOp
          ? 'account_playlist_videos'
          : 'music_playlist_tracks',
      'url': playlist.url,
      if (_webSession != null) 'session': _webSession,
    });
    final raw =
        (data[useAccountPlaylistOp ? 'results' : 'tracks'] as List<dynamic>? ??
                const [])
            .whereType<Map<String, dynamic>>()
            .map(TrackItem.fromCoreJson);
    final combined = <String, TrackItem>{};
    for (final track in raw) {
      if (track.id.isEmpty) continue;
      final cached = _downloadManager.library[track.id];
      combined.putIfAbsent(
        track.id,
        () => cached == null
            ? track
            : track.copyWith(
                filePath: cached.filePath,
                bytes: cached.bytes,
                isDownloaded: true,
              ),
      );
    }
    return combined.values.toList(growable: false);
  }

  Future<void> _openPlaylistCardMenu(
    BuildContext anchorContext,
    AccountPlaylist playlist, {
    bool useAccountPlaylistOp = false,
  }) async {
    final action = await _showContextMenu(anchorContext, const [
      (value: 'play', label: '재생', enabled: true),
      (value: 'play_music', label: '음악 재생', enabled: true),
    ]);
    if (!mounted || action == null) return;
    try {
      final tracks = await _fetchPlaylistMenuTracks(
        playlist,
        useAccountPlaylistOp: useAccountPlaylistOp,
      );
      if (!mounted) return;
      if (tracks.isEmpty) {
        _showSnack('재생할 항목이 없습니다.');
        return;
      }
      if (action == 'play') {
        await _openAccountPlaylistVideo(playlist, tracks, 0);
      } else if (action == 'play_music') {
        await _downloadAndPlay(tracks.first, queue: tracks);
      }
    } catch (_) {
      if (mounted) {
        _showSnack('재생목록을 불러오지 못했습니다.');
      }
    }
  }

  Widget _wrapWithChannelNavigator(
    BuildContext context, {
    required int tabIndex,
    required String rootKey,
    required Widget root,
  }) => Navigator(
    key: ValueKey('tab-channel-nav-$tabIndex'),
    onDidRemovePage: (_) {},
    pages: [
      MaterialPage<void>(key: ValueKey(rootKey), child: root),
      ..._channelStackPages(context, tabIndex),
    ],
  );

  Widget _buildVideoWindow(
    BuildContext context,
    VideoWatchSession video, {
    required PlaybackPresentation presentation,
  }) {
    final allowSwipeDown = presentation.allowDismiss;
    return VideoWatchPane(
      allowSwipeDown: allowSwipeDown,
      sheetProgress: allowSwipeDown ? _videoSheetController : null,
      key: const Key('video-watch-pane'),
      session: video,
      surface: InlineVideoSurface(key: _videoSurfaceKey, session: video),
      onMinimize: _minimizeVideoWindow,
      onDragMinimizeUpdate: allowSwipeDown ? _onVideoDragMinimizeUpdate : null,
      onDragMinimizeEnd: allowSwipeDown ? _onVideoDragMinimizeEnd : null,
      onFullscreen: () => _setVideoFullscreen(true),
      onShare: () =>
          unawaited(_videoAction(() => _adapters.shareVideoUrl(video.url))),
      onSave: () => unawaited(_showSaveVideo(video)),
      onSelectVideo: _openVideo,
      onRate: (status) => unawaited(_videoAction(() => video.rate(status))),
      onSubscribe: () => unawaited(_videoAction(video.toggleSubscription)),
      playlistQueue: _videoPlaylistQueue,
      onSelectPlaylistIndex: (index) =>
          unawaited(_openPlaylistQueueIndex(index)),
      onTogglePlaylistRepeat: _toggleVideoPlaylistRepeat,
      onTogglePlaylistShuffle: _toggleVideoPlaylistShuffle,
      onOpenChannel: (url, title, avatar) {
        if (allowSwipeDown) _minimizeVideoWindow();
        _openChannelPage(url, title, avatar, tabIndex: _tabIndex);
      },
    );
  }

  Future<void> _skipToNextTrack() async {
    await _playback.skipToNext();
  }

  Future<void> _skipToPreviousTrack() async {
    await _playback.skipToPrevious();
  }

  Future<void> _togglePlayback() async {
    await _playback.togglePlayPause();
  }

  Future<void> _seekPlayback(int positionMs) async {
    await _playback.seek(positionMs);
  }

  Future<void> _recordErrorReport({
    required String source,
    required String message,
    String? stackTrace,
  }) async {
    await _errorReporter.reportError(
      source: source,
      message: message,
      stackTrace: stackTrace,
    );
    if (mounted) {
      setState(() => _errorLogCount = _errorReporter.logCount);
    }
  }

  String _formatLogTimestamp(int createdAtMs) {
    if (createdAtMs <= 0) {
      return '시간 정보 없음';
    }
    final dt = DateTime.fromMillisecondsSinceEpoch(createdAtMs).toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }

  Future<void> _shareErrorLog(Map<String, dynamic> report) async {
    final title = (report['title'] as String?)?.trim() ?? 'Replica 오류 로그';
    final body = (report['body'] as String?)?.trim() ?? '';
    final fullText = '$title\n\n$body';
    try {
      final cacheDir = _env.cacheDir.isNotEmpty
          ? _env.cacheDir
          : Directory.systemTemp.path;
      final file = await _errorReporter.writeLogShareFile(
        cacheDir: cacheDir,
        report: report,
      );
      final openedNative = await _adapters.shareTextFile(
        path: file.path,
        subject: title,
        text: fullText,
      );
      if (!openedNative && mounted) {
        _showSnack('오류 로그를 클립보드에 복사했습니다.');
      }
    } catch (e) {
      if (mounted) {
        _showSnack(
          '오류 로그 공유 실패: ${e.toString().replaceFirst('Exception: ', '')}',
        );
      }
    }
  }

  double _effectiveSplitWorkspaceWidth(double totalWidth) {
    final maxWorkspace = (totalWidth - _splitDividerGap - _minSplitPaneWidth)
        .clamp(_minSplitPaneWidth, totalWidth);
    return _splitWorkspaceWidth.clamp(_minSplitPaneWidth, maxWorkspace);
  }

  EdgeInsets _paneWindowInsets(
    BuildContext context, {
    required bool fromNowPlaying,
  }) {
    if (_videoFullscreen) {
      return EdgeInsets.zero;
    }
    final size = MediaQuery.sizeOf(context);
    if (!_isSplitLayout(size)) {
      return EdgeInsets.zero;
    }
    final targetOnRight = fromNowPlaying
        ? _nowPlayingOnRight
        : !_nowPlayingOnRight;
    final workspaceW = _effectiveSplitWorkspaceWidth(size.width);
    final playerW = size.width - _splitDividerGap - workspaceW;
    final leftW = _nowPlayingOnRight ? workspaceW : playerW;
    final rightW = _nowPlayingOnRight ? playerW : workspaceW;
    final inset = targetOnRight
        ? leftW + _splitDividerGap
        : rightW + _splitDividerGap;
    return EdgeInsets.only(
      left: targetOnRight ? inset : 0,
      right: targetOnRight ? 0 : inset,
    );
  }

  Future<T?> _showPaneWindow<T>({
    required WidgetBuilder builder,
    bool fromNowPlaying = false,
    bool barrierDismissible = true,
  }) {
    final hostContext = _navigatorKey.currentContext;
    if (hostContext == null) {
      return Future.value(null);
    }
    return showReplicaWindow<T>(
      context: hostContext,
      barrierDismissible: barrierDismissible,
      resolveInsets: (ctx) =>
          _paneWindowInsets(ctx, fromNowPlaying: fromNowPlaying),
      builder: builder,
    );
  }

  bool _isSplitLayout(Size size) =>
      size.shortestSide >= 600.0 &&
      size.width > size.height &&
      size.width - _splitDividerGap >= 720.0;

  Future<void> _openErrorLogDetailDialog(Map<String, dynamic> report) async {
    final title = (report['title'] as String?)?.trim() ?? '오류 로그';
    final body = (report['body'] as String?)?.trim() ?? '';
    final createdAtMs = (report['created_at_ms'] as num?)?.toInt() ?? 0;
    await _showPaneWindow<void>(
      fromNowPlaying: false,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return ReplicaActionWindow(
          title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_formatLogTimestamp(createdAtMs)),
              const SizedBox(height: 12),
              SelectableText(
                body.isEmpty ? '상세 내용이 없습니다.' : body,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => unawaited(_shareErrorLog(report)),
                icon: const Icon(Icons.share_rounded),
                label: const Text('공유'),
              ),
            ],
          ),
          actions: _settingsWindowActions(ctx, () => Navigator.of(ctx).pop()),
        );
      },
    );
  }

  Future<void> _openErrorLogSheet() async {
    var logs = await _errorReporter.listLogs();
    if (!mounted) return;
    setState(() => _errorLogCount = logs.length);
    await _showPaneWindow<void>(
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => ReplicaActionWindow(
          key: const Key('error-log-sheet'),
          title: const Text('오류 로그'),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (logs.isEmpty)
                const Text('저장된 오류 로그가 없습니다.')
              else ...[
                Row(
                  children: [
                    Expanded(child: Text('최신순 · ${logs.length}건')),
                    TextButton(
                      onPressed: () async {
                        await _errorReporter.clearLogs();
                        if (mounted) setState(() => _errorLogCount = 0);
                        if (ctx.mounted) setDialogState(() => logs = const []);
                      },
                      child: const Text('모두 삭제'),
                    ),
                  ],
                ),
                for (final (index, report) in logs.indexed)
                  ListTile(
                    key: Key('error-log-item-$index'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      (report['title'] as String?)?.trim() ?? '오류 로그',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      _formatLogTimestamp(
                        (report['created_at_ms'] as num?)?.toInt() ?? 0,
                      ),
                    ),
                    trailing: IconButton(
                      key: Key('error-log-share-$index'),
                      tooltip: '공유',
                      onPressed: () => unawaited(_shareErrorLog(report)),
                      icon: const Icon(
                        Icons.share_rounded,
                        color: replicaAccentColor,
                      ),
                    ),
                    onTap: () => unawaited(_openErrorLogDetailDialog(report)),
                  ),
              ],
            ],
          ),
          actions: _settingsWindowActions(ctx, () => Navigator.of(ctx).pop()),
        ),
      ),
    );
  }

  void _openNowPlayingSheet({bool split = false}) {
    if (_activeTrack == null) {
      return;
    }
    _musicDismissController.value = 0.0;
    _splitTransitionToVideo = false;
    setState(() {
      _preferredMedia = _MediaWindow.music;
      _videoExpanded = false;
      _isNowPlayingOpen = !split;
    });
    _syncOverlayMounts();
    if (split) {
      unawaited(
        _splitMediaController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      unawaited(_nowPlayingSheetController.forward());
    }
  }

  void _closeNowPlayingSheet() {
    _musicDismissController.value = 0.0;
    if ((!_isNowPlayingOpen && _nowPlayingSheetController.value == 0) ||
        !mounted) {
      return;
    }
    setState(() => _isNowPlayingOpen = false);
    _syncOverlayMounts();
    unawaited(_nowPlayingSheetController.reverse());
  }

  void _dismissMusicDock() {
    _closeNowPlayingSheet();
    unawaited(_playback.pauseForVideo());
    setState(() => _musicDockDismissed = true);
  }

  void _onNowPlayingDragDismissUpdate(double dragDy) {
    final h = MediaQuery.sizeOf(context).height;
    if (h <= 0) return;
    _nowPlayingSheetController.value = (1.0 - dragDy / h).clamp(0.0, 1.0);
  }

  void _onNowPlayingDragDismissEnd(double velocity) {
    if (_nowPlayingSheetController.value < 0.88 || velocity > 280) {
      _closeNowPlayingSheet();
    } else {
      unawaited(
        _nowPlayingSheetController.animateTo(
          1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Widget _buildMusicPlaybackPane(
    BuildContext context, {
    required PlaybackPresentation presentation,
  }) => Semantics(
    container: true,
    label: '음악 재생창',
    child: _buildMusicPlaybackContent(
      context,
      allowDismiss: presentation.allowDismiss,
    ),
  );

  Widget _buildMusicPlaybackContent(
    BuildContext context, {
    required bool allowDismiss,
  }) {
    if (_activeTrack == null || _musicDockDismissed) {
      final theme = Theme.of(context);
      final isDark = theme.brightness == Brightness.dark;
      return ColoredBox(
        key: const Key('now-playing-empty-pane'),
        color: isDark ? const Color(0xFF141418) : const Color(0xFFF3F3F7),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.music_note_rounded,
                  size: 56,
                  color: theme.colorScheme.onSurfaceVariant.withValues(
                    alpha: 0.45,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '재생 중인 곡 없음',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '곡을 선택해 재생하세요.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return NowPlayingSheet(
      stateListenable: _playback.snapshot,
      onTogglePlay: () => unawaited(_togglePlayback()),
      onSkipPrevious: () => unawaited(_skipToPreviousTrack()),
      onSkipNext: () => unawaited(_skipToNextTrack()),
      onSeek: (ms) => unawaited(_seekPlayback(ms)),
      onToggleShuffle: _playback.toggleShuffle,
      onCycleRepeat: _playback.cycleRepeatMode,
      onSelectQueueTrack: (track) =>
          unawaited(_downloadAndPlay(track, queue: _playback.queue)),
      onGetVolume: _adapters.getMediaVolume,
      onSetVolume: _adapters.setMediaVolume,
      volumeStream: _adapters.mediaVolumeStream,
      onClose: allowDismiss ? _closeNowPlayingSheet : null,
      onDragDismissUpdate: allowDismiss ? _onNowPlayingDragDismissUpdate : null,
      onDragDismissEnd: allowDismiss ? _onNowPlayingDragDismissEnd : null,
      allowDismiss: allowDismiss,
      onOpenTrackMenu: (anchorContext, track) async {
        track = _downloadManager.library.resolve(track);
        final action = await _showContextMenu(anchorContext, [
          (
            value: 'watch_video',
            label: '영상으로 보기',
            enabled: _adapters.supportsInlineVideo,
          ),
          (value: 'open_channel', label: '채널 열기', enabled: track.id.isNotEmpty),
          (value: 'add_to_playlist', label: '음악 재생목록에 추가', enabled: true),
          (value: 'delete', label: '로컬 파일 삭제', enabled: track.isDownloaded),
        ]);
        if (action != null && mounted) {
          if (action == 'watch_video') {
            _openVideo(track);
          } else if (action == 'open_channel') {
            if (allowDismiss) _closeNowPlayingSheet();
            await _openChannelForTrack(track, null);
          } else if (action == 'delete') {
            await _deleteDownloadedTrack(track, removeFromQueue: true);
          } else {
            await _handleTrackMenuAction(
              action,
              track,
              queue: _playback.queue,
              fromNowPlaying: true,
            );
          }
        }
      },
    );
  }

  Future<void> _deleteDownloadedTrack(
    TrackItem track, {
    bool removeFromQueue = false,
    bool showSuccess = true,
  }) async {
    if (_env.storageDir.isEmpty) {
      return;
    }
    final isActiveTrack = _playback.activeTrack?.id == track.id;
    try {
      if (isActiveTrack) {
        await _playback.stop();
      }
      _downloadManager.removeFromDownloadedIndex(track.id);
      await widget.core.invoke({
        'op': 'delete_downloaded',
        'video_id': track.id,
        'storage_dir': _env.storageDir,
      });
      await _refreshDownloadedTracks();
      if (isActiveTrack || removeFromQueue) {
        await _playback.removeTrackFromQueueAndAdvance(track.id);
      }
      if (showSuccess) _showSnack('로컬 음원을 삭제했습니다.');
    } catch (e) {
      _showSnack('삭제 실패: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<bool> _ensureStoragePermissionForDownload() async {
    final hasPermission = await _adapters.hasStoragePermission();
    if (!hasPermission) {
      if (mounted) {
        _showSnack('ReplicaMusic 폴더 저장을 위해 모든 파일 접근 권한을 허용해 주세요.');
      }
      await _adapters.openStoragePermissionSettings();
      return false;
    }
    return true;
  }

  bool _canAutoDownloadPlaylist(PlaylistItem playlist) =>
      playlist.isRemote && !_isHistoryPlaylist(playlist);

  Future<bool> _isAutomaticDownloadAllowed(String playlistId) async {
    if (!mounted || _webSession == null) return false;
    final mode = _autoDownloadByPlaylist[playlistId];
    if (mode == _PlaylistAutoDownload.always) return true;
    if (mode != _PlaylistAutoDownload.wifiOnly) return false;
    final onWifi = await _adapters.isWifiConnected();
    if (!mounted || _webSession == null) return false;
    final currentMode = _autoDownloadByPlaylist[playlistId];
    return currentMode == _PlaylistAutoDownload.always ||
        (currentMode == _PlaylistAutoDownload.wifiOnly && onWifi);
  }

  void _maybeAutoDownload(PlaylistItem playlist, List<TrackItem> tracks) {
    if (mounted &&
        _webSession != null &&
        _canAutoDownloadPlaylist(playlist) &&
        _autoDownloadByPlaylist.containsKey(playlist.id)) {
      unawaited(
        _downloadAllPlaylistTracks(
          playlist.copyWith(tracks: tracks),
          automatic: true,
        ),
      );
    }
  }

  Future<void> _downloadAllPlaylistTracks(
    PlaylistItem playlist, {
    bool automatic = false,
  }) async {
    if (_playlistDownloadProgress.containsKey(playlist.id) ||
        playlist.tracks.isEmpty) {
      return;
    }
    if (_env.storageDir.isEmpty) {
      if (!automatic) _showSnack('저장소 경로가 준비되지 않았습니다.');
      return;
    }
    final pending = playlist.tracks
        .where((t) => _downloadManager.resolveLocalPath(t) == null)
        .toList(growable: false);
    if (pending.isEmpty) {
      if (!automatic) _showSnack('모든 곡이 이미 다운로드되어 있습니다.');
      return;
    }
    if (automatic && !await _isAutomaticDownloadAllowed(playlist.id)) return;
    final permitted = automatic
        ? await _adapters.hasStoragePermission()
        : await _ensureStoragePermissionForDownload();
    if (!permitted || _playlistDownloadProgress.containsKey(playlist.id)) {
      return;
    }
    if (!mounted) {
      return;
    }
    _cancelledBulkPlaylists.remove(playlist.id);
    setState(() {
      _playlistDownloadProgress[playlist.id] = (done: 0, total: pending.length);
    });
    var succeeded = 0;
    var finished = 0;
    var nextIndex = 0;
    var consecutiveErrors = 0;
    var aborted = false;
    var abortedByError = false;
    const maxBulkConcurrency = 3;
    const maxConsecutiveErrors = 5;
    final workerCount = pending.length < maxBulkConcurrency
        ? pending.length
        : maxBulkConcurrency;
    try {
      await Future.wait(
        List<Future<void>>.generate(workerCount, (_) async {
          while (true) {
            if (!mounted ||
                aborted ||
                _cancelledBulkPlaylists.contains(playlist.id)) {
              return;
            }
            if (nextIndex >= pending.length ||
                (automatic &&
                    !await _isAutomaticDownloadAllowed(playlist.id))) {
              return;
            }
            if (!mounted ||
                aborted ||
                _cancelledBulkPlaylists.contains(playlist.id)) {
              return;
            }
            final idx = nextIndex++;
            if (idx >= pending.length) {
              return;
            }
            final track = pending[idx];
            try {
              final path = await _downloadManager.ensureLocalFile(
                track,
                allowNetwork: true,
                highPriority: false,
                isBulk: true,
                priority: automatic
                    ? DownloadPriority.automatic
                    : DownloadPriority.manual,
              );
              if (path != null && path.isNotEmpty) {
                succeeded++;
                consecutiveErrors = 0;
              } else {
                aborted = true;
              }
            } catch (_) {
              consecutiveErrors++;
              if (consecutiveErrors >= maxConsecutiveErrors) {
                aborted = true;
                abortedByError = true;
              }
            } finally {
              finished++;
              if (mounted) {
                setState(() {
                  _playlistDownloadProgress[playlist.id] = (
                    done: finished,
                    total: pending.length,
                  );
                });
              }
            }
          }
        }),
      );
      final wasCancelled = _cancelledBulkPlaylists.remove(playlist.id);
      if (mounted && !automatic) {
        if (wasCancelled) {
          _showSnack('$succeeded / ${pending.length}곡 다운로드 후 취소했습니다.');
        } else if (abortedByError) {
          _showSnack(
            '연속 오류로 다운로드를 중단했습니다 ($succeeded / ${pending.length}곡 완료).',
          );
        } else {
          _showSnack('$succeeded / ${pending.length}곡 다운로드를 완료했습니다.');
        }
      }
    } finally {
      _cancelledBulkPlaylists.remove(playlist.id);
      if (mounted) {
        setState(() {
          _playlistDownloadProgress.remove(playlist.id);
        });
        if (_playlistDownloadProgress.isEmpty && succeeded > 0) {
          unawaited(_runStorageCleanup());
        }
      }
    }
  }

  Future<void> _removeTrackFromPlaylist(
    PlaylistItem playlist,
    TrackItem track,
  ) async {
    final gen = _sessionGeneration;
    if (!mounted || gen != _sessionGeneration) {
      return;
    }
    final isHistory = _isHistoryPlaylist(playlist);
    final newTs = isHistory ? 0 : nextPlaylistTimestamp(playlist.updatedAt);
    final newRemoteTitle = isHistory
        ? playlist.remoteTitle
        : buildVersionedRemoteTitle(playlist.remoteTitle, newTs);

    setState(() {
      _rawPlaylists = _rawPlaylists
          .map((pl) {
            if (pl.id != playlist.id) {
              return pl;
            }
            final remaining = pl.tracks
                .where((t) => t.id != track.id)
                .toList(growable: false);
            return pl.copyWith(
              remoteTitle: newRemoteTitle,
              updatedAt: newTs,
              tracks: remaining,
              thumbnail: remaining.isNotEmpty ? remaining.first.thumbnail : '',
            );
          })
          .toList(growable: false);
    });
    await _saveCachedPlaylists();
    _showSnack('음악 재생목록에서 "${track.title}"을(를) 삭제했습니다.');

    if (playlist.isRemote && _webSession != null) {
      _beginPlaylistSync(playlist.id);
      try {
        await widget.core.invoke({
          'op': 'remove_from_playlist',
          'playlist_id': playlist.id,
          'video_id': track.id,
          if (track.setVideoId != null) 'set_video_id': track.setVideoId,
          if (!isHistory) 'new_remote_title': newRemoteTitle,
          'session': _webSession,
        });
      } catch (_) {
        if (mounted && gen == _sessionGeneration) {
          setState(() {
            _rawPlaylists = _rawPlaylists
                .map(
                  (pl) => pl.id == playlist.id
                      ? pl.copyWith(hasPendingLocalEdit: true)
                      : pl,
                )
                .toList(growable: false);
          });
          await _saveCachedPlaylists();
        }
      } finally {
        _endPlaylistSync(playlist.id);
      }
    }
  }

  Future<PlaylistItem> _ensurePlaylistTracksLoaded(
    PlaylistItem playlist,
  ) async {
    if (playlist.tracks.isNotEmpty ||
        !playlist.isRemote ||
        _loadedRemotePlaylistIds.contains(playlist.id)) {
      return playlist;
    }
    await _loadPlaylistTracks(playlist);
    for (final item in _rawPlaylists) {
      if (item.id == playlist.id) {
        return item;
      }
    }
    return playlist;
  }

  Future<void> _playPlaylistFromStart(PlaylistItem playlist) async {
    if (playlist.tracks.isNotEmpty ||
        !playlist.isRemote ||
        _loadedRemotePlaylistIds.contains(playlist.id)) {
      if (playlist.tracks.isEmpty) {
        _showSnack('재생할 곡이 없습니다.');
        return;
      }
      await _downloadAndPlay(playlist.tracks.first, queue: playlist.tracks);
      return;
    }
    final gen = _sessionGeneration;
    final firstPage = Completer<List<TrackItem>>();
    int? boundQueueGen;
    List<TrackItem>? pendingAppend;
    void onPage(List<TrackItem> tracks) {
      if (tracks.isEmpty) return;
      if (!firstPage.isCompleted) {
        firstPage.complete(tracks);
        return;
      }
      if (boundQueueGen case final activeGen?) {
        _playback.appendTracksToQueue(
          tracks,
          expectedQueueGeneration: activeGen,
        );
      } else {
        pendingAppend = tracks;
      }
    }

    final listeners = _playlistPageListeners.putIfAbsent(playlist.id, () => []);
    listeners.add(onPage);
    final loadFuture = _loadPlaylistTracks(playlist).whenComplete(() {
      listeners.remove(onPage);
      if (listeners.isEmpty) _playlistPageListeners.remove(playlist.id);
      if (!firstPage.isCompleted) {
        for (final item in _rawPlaylists) {
          if (item.id == playlist.id) {
            firstPage.complete(item.tracks);
            return;
          }
        }
        firstPage.complete(const []);
      }
    });
    unawaited(loadFuture);
    final initialTracks = await firstPage.future;
    if (!mounted || gen != _sessionGeneration) return;
    if (initialTracks.isEmpty) {
      _showSnack('재생할 곡이 없습니다.');
      return;
    }
    await _downloadAndPlay(initialTracks.first, queue: initialTracks);
    if (!mounted || gen != _sessionGeneration) return;
    boundQueueGen = _playback.queueGeneration;
    final extra = pendingAppend;
    pendingAppend = null;
    if (extra != null && extra.isNotEmpty) {
      _playback.appendTracksToQueue(
        extra,
        expectedQueueGeneration: boundQueueGen,
      );
    }
  }

  Future<void> _playPlaylistShuffled(PlaylistItem playlist) async {
    final loaded = await _ensurePlaylistTracksLoaded(playlist);
    if (loaded.tracks.isEmpty) {
      _showSnack('재생할 곡이 없습니다.');
      return;
    }
    await _playback.playQueueShuffled(loaded.tracks);
  }

  Future<void> _deletePlaylist(PlaylistItem playlist) async {
    final title = _cachedDisplayPlaylistTitle(playlist.remoteTitle);
    final gen = _sessionGeneration;
    if (playlist.isRemote && _webSession != null) {
      _beginPlaylistSync(playlist.id);
      try {
        await widget.core.invoke({
          'op': 'delete_playlist',
          'playlist_id': playlist.id,
          'session': _webSession,
        });
      } catch (e) {
        if (mounted && gen == _sessionGeneration) {
          _showSnack(
            'YouTube 음악 재생목록 삭제 실패: ${e.toString().replaceFirst('Exception: ', '')}',
          );
        }
        return;
      } finally {
        _endPlaylistSync(playlist.id);
      }
    }
    if (!mounted || gen != _sessionGeneration) {
      return;
    }
    setState(() {
      _rawPlaylists = _rawPlaylists
          .where((pl) => pl.id != playlist.id)
          .toList(growable: false);
      if (_selectedPlaylistId == playlist.id) {
        _selectedPlaylistId = null;
      }
    });
    await _saveCachedPlaylists();
    _showSnack('"$title" 음악 재생목록을 삭제했습니다.');
  }

  Future<void> _handleTrackMenuAction(
    String action,
    TrackItem track, {
    required List<TrackItem> queue,
    PlaylistItem? playlist,
    bool fromNowPlaying = false,
  }) async {
    switch (action) {
      case 'play':
        await _downloadAndPlay(track, queue: queue);
        break;
      case 'play_next':
        await _playback.playNextInQueue(track);
        _showSnack('다음에 재생합니다.');
        break;
      case 'add_to_queue':
        await _playback.addToQueueEnd(track);
        _showSnack('현재 음악 재생목록에 추가했습니다.');
        break;
      case 'remove_from_playlist':
        if (playlist != null) {
          await _removeTrackFromPlaylist(playlist, track);
        }
        break;
      case 'add_to_playlist':
        await _addTrackToPlaylistFlow(track, fromNowPlaying: fromNowPlaying);
        break;
      case 'delete':
        await _deleteDownloadedTrack(track);
        break;
    }
  }

  Future<String?> _showContextMenu(
    BuildContext anchorContext,
    List<({String value, String label, bool enabled})> items,
  ) async {
    final navState = _navigatorKey.currentState;
    final box = anchorContext.findRenderObject() as RenderBox?;
    if (navState == null || box == null || !box.hasSize) {
      return null;
    }
    final anchorPos = box.localToGlobal(Offset.zero);
    final anchorSize = box.size;
    final screen = MediaQuery.sizeOf(anchorContext);
    final mediaPadding = MediaQuery.paddingOf(anchorContext);
    const menuWidth = 200.0;
    const itemHeight = 48.0;
    final safeTop = mediaPadding.top + 12;
    final safeBottom = (screen.height - mediaPadding.bottom - 12).clamp(
      safeTop,
      double.infinity,
    );
    final menuHeight = (items.length * itemHeight + 16).clamp(
      0.0,
      safeBottom - safeTop,
    );

    final left = (anchorPos.dx + anchorSize.width - menuWidth).clamp(
      12.0,
      (screen.width - menuWidth - 12.0).clamp(12.0, screen.width),
    );
    var top = anchorPos.dy + anchorSize.height + 6.0;
    if (top + menuHeight > safeBottom) {
      top = anchorPos.dy - menuHeight - 6;
    }
    top = top.clamp(safeTop, safeBottom - menuHeight);

    return navState.push<String>(
      PageRouteBuilder<String>(
        opaque: false,
        barrierDismissible: false,
        transitionDuration: const Duration(milliseconds: 140),
        reverseTransitionDuration: const Duration(milliseconds: 100),
        pageBuilder: (routeContext, _, _) {
          final theme = Theme.of(routeContext);
          final isDark = theme.brightness == Brightness.dark;
          final bgColor = isDark
              ? const Color(0xFF242428)
              : const Color(0xFFFFFFFF);
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(routeContext).pop(),
                  onPanStart: (_) => Navigator.of(routeContext).pop(),
                ),
              ),
              Positioned(
                left: left,
                top: top,
                width: menuWidth,
                height: menuHeight,
                child: Material(
                  color: bgColor,
                  elevation: 10,
                  shadowColor: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      for (final item in items)
                        InkWell(
                          onTap: item.enabled
                              ? () => Navigator.of(routeContext).pop(item.value)
                              : null,
                          child: SizedBox(
                            height: itemHeight,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  item.label,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: item.enabled
                                        ? theme.colorScheme.onSurface
                                        : theme.colorScheme.onSurfaceVariant
                                              .withValues(alpha: 0.4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  Future<void> _submitVideoFeedback(
    TrackItem track, {
    required bool dontRecommendChannel,
  }) async {
    final token = dontRecommendChannel
        ? track.dontRecommendChannelToken
        : track.notInterestedToken;
    bool shouldRemove(TrackItem item) {
      if (item.id == track.id) return true;
      if (!dontRecommendChannel) return false;
      if (track.channelUrl != null &&
          track.channelUrl!.isNotEmpty &&
          item.channelUrl == track.channelUrl) {
        return true;
      }
      return track.artist.isNotEmpty && item.artist == track.artist;
    }

    setState(() {
      for (final feed in [
        _homeFeed,
        _subscriptionsFeed,
        ..._channelFeeds.values,
        _searchFeed,
      ]) {
        feed.results = feed.results
            .where((item) => !shouldRemove(item))
            .toList(growable: false);
        if (feed.shortsShelves.isNotEmpty) {
          feed.shortsShelves = feed.shortsShelves
              .map(
                (shelf) => (
                  insertIndex: shelf.insertIndex,
                  title: shelf.title,
                  items: shelf.items
                      .where((item) => !shouldRemove(item))
                      .toList(growable: false),
                ),
              )
              .where((shelf) => shelf.items.isNotEmpty)
              .toList(growable: false);
        }
      }
    });
    _showSnack(
      dontRecommendChannel ? '이 채널을 추천하지 않도록 표시했습니다.' : '관심 없음으로 표시했습니다.',
    );
    if (token != null && token.isNotEmpty) {
      try {
        await widget.core.invoke({
          'op': 'video_feedback',
          'feedback_token': token,
          if (_webSession != null) 'session': _webSession,
        });
      } catch (_) {}
    }
  }

  Future<void> _openTrackContextMenu(
    BuildContext anchorContext,
    TrackItem track, {
    required List<TrackItem> queue,
    PlaylistItem? playlist,
    bool fromSearch = false,
  }) async {
    track = _downloadManager.library.resolve(track);
    final action = await _showContextMenu(anchorContext, [
      if (fromSearch)
        (value: 'play_music', label: '음악 재생', enabled: true)
      else
        (
          value: 'play_video',
          label: '영상 재생',
          enabled: _adapters.supportsInlineVideo,
        ),
      (value: 'play_next', label: '다음에 재생', enabled: true),
      (value: 'add_to_queue', label: '현재 음악 재생목록에 추가', enabled: true),
      (value: 'add_to_playlist', label: '음악 재생목록에 추가', enabled: true),
      (value: 'open_channel', label: '채널 열기', enabled: track.id.isNotEmpty),
      if (fromSearch) ...[
        (value: 'not_interested', label: '관심 없음', enabled: true),
        (value: 'dont_recommend_channel', label: '채널 관심 없음', enabled: true),
      ],
      if (playlist != null)
        (value: 'remove_from_playlist', label: '음악 재생목록에서 삭제', enabled: true),
      (value: 'delete', label: '로컬 파일 삭제', enabled: track.isDownloaded),
    ]);
    if (action != null && mounted) {
      if (action == 'play_video') {
        _openVideo(track);
        return;
      }
      if (action == 'open_channel') {
        await _openChannelForTrack(track, null);
        return;
      }
      if (action == 'not_interested') {
        await _submitVideoFeedback(track, dontRecommendChannel: false);
        return;
      }
      if (action == 'dont_recommend_channel') {
        await _submitVideoFeedback(track, dontRecommendChannel: true);
        return;
      }
      await _handleTrackMenuAction(
        action == 'play_music' ? 'play' : action,
        track,
        queue: queue,
        playlist: playlist,
      );
    }
  }

  Widget _buildTrackContextMenuButton(
    BuildContext context,
    TrackItem track, {
    required List<TrackItem> queue,
    PlaylistItem? playlist,
    bool fromSearch = false,
  }) {
    final theme = Theme.of(context);
    return Builder(
      builder: (anchorContext) {
        return Tooltip(
          message: '더보기',
          child: InkWell(
            key: Key('track-more-${track.id}'),
            customBorder: const CircleBorder(),
            onTap: () => unawaited(
              _openTrackContextMenu(
                anchorContext,
                track,
                queue: queue,
                playlist: playlist,
                fromSearch: fromSearch,
              ),
            ),
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(
                Icons.more_vert,
                size: 22,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _playMusicPlaylistAsVideo(PlaylistItem playlist) async {
    final loaded = await _ensurePlaylistTracksLoaded(playlist);
    if (!mounted) return;
    if (loaded.tracks.isEmpty) {
      _showSnack('재생할 곡이 없습니다.');
      return;
    }
    final title = _displayTitleForPlaylist(loaded);
    await _openAccountPlaylistVideo(
      AccountPlaylist(
        id: loaded.id,
        title: title,
        url: '/playlist?list=${loaded.id}',
        subtitle: '${loaded.tracks.length}곡',
        thumbnail: _playlistCoverUrl(loaded) ?? '',
        itemCount: '${loaded.tracks.length}',
      ),
      loaded.tracks,
      0,
    );
  }

  Widget _buildPlaylistRowContextMenuButton(
    BuildContext context,
    PlaylistItem playlist, {
    bool onCard = false,
  }) {
    final theme = Theme.of(context);
    final isAllSongs = playlist.id == _allSongsPlaylistId;
    return Builder(
      builder: (anchorContext) {
        return Tooltip(
          message: '더보기',
          child: InkWell(
            key: isAllSongs ? const Key('playlist-more-all-songs') : null,
            customBorder: const CircleBorder(),
            onTap: () async {
              final isSpecial = isAllSongs || _isHistoryPlaylist(playlist);
              final dl = _playlistDownloadProgress[playlist.id];
              final action = await _showContextMenu(anchorContext, [
                (value: 'play', label: '재생', enabled: true),
                (value: 'play_video', label: '영상으로 재생', enabled: true),
                (value: 'shuffle', label: '랜덤 재생', enabled: true),
                if (!isSpecial)
                  (
                    value: dl != null ? 'cancel_download_all' : 'download_all',
                    label: dl != null
                        ? '다운로드 취소 (${dl.done}/${dl.total})'
                        : '다운로드',
                    enabled: true,
                  ),
                if (!isSpecial)
                  (
                    value: 'delete_playlist',
                    label: '음악 재생목록 삭제',
                    enabled: true,
                  ),
              ]);
              if (action == null || !mounted) {
                return;
              }
              switch (action) {
                case 'play':
                  await _playPlaylistFromStart(playlist);
                  break;
                case 'play_video':
                  await _playMusicPlaylistAsVideo(playlist);
                  break;
                case 'shuffle':
                  await _playPlaylistShuffled(playlist);
                  break;
                case 'download_all':
                  final loaded = await _ensurePlaylistTracksLoaded(playlist);
                  if (mounted) {
                    await _downloadAllPlaylistTracks(loaded);
                  }
                  break;
                case 'cancel_download_all':
                  _cancelledBulkPlaylists.add(playlist.id);
                  _showSnack('다운로드 취소를 요청했습니다.');
                  break;
                case 'delete_playlist':
                  await _deletePlaylist(playlist);
                  break;
              }
            },
            child: SizedBox(
              width: 36,
              height: 36,
              child: Padding(
                padding: EdgeInsets.only(left: onCard ? 8 : 0),
                child: Icon(
                  Icons.more_vert,
                  size: 22,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<bool> _pushLocalPlaylistToRemote(
    PlaylistItem playlist,
    List<TrackItem> desiredTracks, {
    String? targetRemoteTitle,
    int? targetUpdatedAt,
  }) async {
    final session = _webSession;
    final gen = _sessionGeneration;
    if (session == null || !playlist.isRemote) {
      return false;
    }
    final isHistory = _isHistoryPlaylist(playlist);
    final resolvedTs = isHistory
        ? 0
        : (targetUpdatedAt != null && targetUpdatedAt > 0
              ? targetUpdatedAt
              : (playlist.updatedAt > 0
                    ? playlist.updatedAt
                    : nextPlaylistTimestamp(0)));
    final resolvedRemoteTitle = isHistory
        ? playlist.remoteTitle
        : (targetRemoteTitle ??
              buildVersionedRemoteTitle(playlist.remoteTitle, resolvedTs));
    _beginPlaylistSync(playlist.id);
    try {
      final data = await widget.core.invoke({
        'op': 'sync_playlist_tracks',
        'playlist_id': playlist.id,
        'video_ids': desiredTracks.map((t) => t.id).toList(growable: false),
        if (!isHistory) 'new_remote_title': resolvedRemoteTitle,
        'session': session,
      });
      if (!mounted || gen != _sessionGeneration || _webSession == null) {
        return false;
      }
      final rawList = (data['tracks'] as List<dynamic>?) ?? const [];
      final downloadedMap = {for (final t in _downloadedTracks) t.id: t};
      final syncedTracks = rawList
          .whereType<Map<String, dynamic>>()
          .map((item) {
            final parsed = TrackItem.fromCoreJson(item);
            final cached = downloadedMap[parsed.id];
            return cached != null
                ? parsed.copyWith(
                    filePath: cached.filePath,
                    bytes: cached.bytes,
                    isDownloaded: true,
                  )
                : parsed;
          })
          .toList(growable: false);
      final finalTracks = syncedTracks.isEmpty && desiredTracks.isNotEmpty
          ? desiredTracks
          : syncedTracks;
      _loadedRemotePlaylistIds.add(playlist.id);
      setState(() {
        _rawPlaylists = _rawPlaylists
            .map(
              (p) => p.id == playlist.id
                  ? p.copyWith(
                      remoteTitle: resolvedRemoteTitle,
                      updatedAt: resolvedTs,
                      tracks: finalTracks,
                      hasPendingLocalEdit: false,
                      thumbnail: finalTracks.isNotEmpty
                          ? finalTracks.first.thumbnail
                          : '',
                    )
                  : p,
            )
            .toList(growable: false);
      });
      await _saveCachedPlaylists();
      _maybeAutoDownload(playlist, finalTracks);
      return true;
    } catch (_) {
      return false;
    } finally {
      _endPlaylistSync(playlist.id);
    }
  }

  void _enterPlaylistEditMode(PlaylistItem playlist, TrackItem selectedTrack) {
    if (_isSavingPlaylistEdit || _isSavingPlaylistSettings) return;
    setState(() {
      _isEditingPlaylist = true;
      _editingTracks = List<TrackItem>.of(playlist.tracks);
      _selectedEditingTracks
        ..clear()
        ..add(selectedTrack);
    });
  }

  void _cancelPlaylistEditMode() {
    if (_isSavingPlaylistEdit) return;
    setState(() {
      _isEditingPlaylist = false;
      _editingTracks = const [];
      _selectedEditingTracks.clear();
    });
  }

  Future<void> _confirmPlaylistEditMode(PlaylistItem playlist) async {
    if (_isSavingPlaylistEdit) {
      return;
    }
    final edited = List<TrackItem>.unmodifiable(_editingTracks);
    final unchanged =
        edited.length == playlist.tracks.length &&
        List<bool>.generate(
          edited.length,
          (i) => edited[i].id == playlist.tracks[i].id,
        ).every((e) => e);
    if (unchanged) {
      _cancelPlaylistEditMode();
      return;
    }
    setState(() => _isSavingPlaylistEdit = true);
    try {
      if (!mounted) {
        return;
      }
      if (playlist.id == _allSongsPlaylistId) {
        final keptIds = edited.map((track) => track.id).toSet();
        final activeId = _playback.activeTrack?.id;
        final removed = playlist.tracks.where(
          (track) => !keptIds.contains(track.id),
        );
        for (final track in removed.where((track) => track.id != activeId)) {
          await _deleteDownloadedTrack(
            track,
            removeFromQueue: true,
            showSuccess: false,
          );
        }
        for (final track in removed.where((track) => track.id == activeId)) {
          await _deleteDownloadedTrack(
            track,
            removeFromQueue: true,
            showSuccess: false,
          );
        }
        if (mounted) {
          setState(() {
            _isEditingPlaylist = false;
            _editingTracks = const [];
            _selectedEditingTracks.clear();
          });
        }
        return;
      }
      final isHistory = _isHistoryPlaylist(playlist);
      final newTs = isHistory ? 0 : nextPlaylistTimestamp(playlist.updatedAt);
      final newRemoteTitle = isHistory
          ? playlist.remoteTitle
          : buildVersionedRemoteTitle(playlist.remoteTitle, newTs);
      setState(() {
        _rawPlaylists = _rawPlaylists
            .map(
              (p) => p.id == playlist.id
                  ? p.copyWith(
                      remoteTitle: newRemoteTitle,
                      updatedAt: newTs,
                      tracks: edited,
                      hasPendingLocalEdit: playlist.isRemote,
                      thumbnail: edited.isNotEmpty
                          ? edited.first.thumbnail
                          : '',
                    )
                  : p,
            )
            .toList(growable: false);
        _isEditingPlaylist = false;
        _editingTracks = const [];
        _selectedEditingTracks.clear();
      });
      await _saveCachedPlaylists();
      if (playlist.isRemote && _webSession != null) {
        await _pushLocalPlaylistToRemote(
          playlist.copyWith(remoteTitle: newRemoteTitle, updatedAt: newTs),
          edited,
          targetRemoteTitle: isHistory ? null : newRemoteTitle,
          targetUpdatedAt: isHistory ? null : newTs,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingPlaylistEdit = false);
      }
    }
  }

  Future<void> _showPlaylistSettingsDialog(PlaylistItem playlist) async {
    final originalName = _displayTitleForPlaylist(playlist);
    final canRename =
        playlist.id != _allSongsPlaylistId && !_isHistoryPlaylist(playlist);
    final canAutoDownload = _canAutoDownloadPlaylist(playlist);
    final generation = _sessionGeneration;
    var name = originalName;
    var autoDownload =
        _autoDownloadByPlaylist[playlist.id] ?? _PlaylistAutoDownload.off;
    final confirmed = await _showPaneWindow<bool>(
      builder: (_) => StatefulBuilder(
        builder: (context, update) => ReplicaActionWindow(
          key: const Key('playlist-settings-dialog'),
          title: const Text('음악 재생목록 설정'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('playlist-settings-name'),
                initialValue: originalName,
                readOnly: !canRename,
                decoration: const InputDecoration(labelText: '음악 재생목록 이름'),
                onChanged: (value) => update(() => name = value.trim()),
              ),
              const SizedBox(height: 16),
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('자동 다운로드'),
              ),
              RadioGroup<_PlaylistAutoDownload>(
                groupValue: autoDownload,
                onChanged: (value) {
                  if (value != null) update(() => autoDownload = value);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final mode in _PlaylistAutoDownload.values)
                      RadioListTile<_PlaylistAutoDownload>(
                        key: ValueKey('playlist-auto-download-${mode.name}'),
                        value: mode,
                        enabled: canAutoDownload,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(mode.label),
                      ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            ReplicaWindowAction(
              label: '취소',
              onPressed: () => Navigator.of(context).pop(),
            ),
            ReplicaWindowAction(
              key: const Key('playlist-settings-save'),
              label: '저장',
              onPressed: name.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted || generation != _sessionGeneration) {
      return;
    }
    final current = _rawPlaylists
        .where((item) => item.id == playlist.id)
        .firstOrNull;
    if (current == null) return;

    setState(() => _isSavingPlaylistSettings = true);
    try {
      if (canRename && name != originalName) {
        final formattedTitle = widget.core.toRemotePlaylistTitle(name);
        if (formattedTitle == null || isHistoryRemoteTitle(formattedTitle)) {
          _showSnack('사용할 수 없는 음악 재생목록 이름입니다.');
          return;
        }
        final timestamp = nextPlaylistTimestamp(current.updatedAt);
        final remoteTitle = buildVersionedRemoteTitle(
          formattedTitle,
          timestamp,
        );
        final session = _webSession;
        final pushRename =
            current.isRemote && session != null && !current.hasPendingLocalEdit;
        if (pushRename) {
          await widget.core.invoke({
            'op': 'rename_playlist',
            'playlist_id': current.id,
            'new_remote_title': remoteTitle,
            'session': session,
          });
        }
        if (!mounted || generation != _sessionGeneration) return;
        setState(() {
          _rawPlaylists = [
            for (final item in _rawPlaylists)
              if (item.id == current.id)
                item.copyWith(
                  remoteTitle: remoteTitle,
                  updatedAt: timestamp,
                  hasPendingLocalEdit:
                      item.hasPendingLocalEdit ||
                      (item.isRemote && !pushRename),
                )
              else
                item,
          ];
        });
        unawaited(_saveCachedPlaylists());
      }
      if (canAutoDownload &&
          mounted &&
          generation == _sessionGeneration &&
          autoDownload !=
              (_autoDownloadByPlaylist[current.id] ??
                  _PlaylistAutoDownload.off)) {
        setState(() {
          if (autoDownload == _PlaylistAutoDownload.off) {
            _autoDownloadByPlaylist.remove(current.id);
          } else {
            _autoDownloadByPlaylist[current.id] = autoDownload;
          }
        });
        unawaited(_saveAppSettings());
        _maybeAutoDownload(current, current.tracks);
      }
    } catch (_) {
      if (mounted && generation == _sessionGeneration) {
        _showSnack('음악 재생목록 설정을 저장하지 못했습니다.');
      }
    } finally {
      if (mounted) setState(() => _isSavingPlaylistSettings = false);
    }
  }

  Widget _buildPlaylistContextMenuButton(
    BuildContext context,
    PlaylistItem playlist,
  ) {
    final isAllSongs = playlist.id == _allSongsPlaylistId;
    final isHistory = _isHistoryPlaylist(playlist);
    return Builder(
      builder: (anchorContext) {
        return Tooltip(
          message: '더보기',
          child: GestureDetector(
            key: const Key('detail-more-button'),
            onTap: () async {
              final dl = _playlistDownloadProgress[playlist.id];
              final action = await _showContextMenu(anchorContext, [
                (
                  value: 'play_video',
                  label: '영상으로 재생',
                  enabled: playlist.tracks.isNotEmpty,
                ),
                (
                  value: 'edit',
                  label: '편집',
                  enabled: !_isSavingPlaylistSettings,
                ),
                if (!isAllSongs && !isHistory) ...[
                  (
                    value: dl != null ? 'cancel_download_all' : 'download_all',
                    label: dl != null
                        ? '다운로드 취소 (${dl.done}/${dl.total})'
                        : '다운로드',
                    enabled: dl != null || playlist.tracks.isNotEmpty,
                  ),
                  (
                    value: 'delete_playlist',
                    label: '음악 재생목록 삭제',
                    enabled: true,
                  ),
                ],
              ]);
              if (action == null || !mounted) {
                return;
              }
              switch (action) {
                case 'play_video':
                  await _playMusicPlaylistAsVideo(playlist);
                  break;
                case 'edit':
                  await _showPlaylistSettingsDialog(playlist);
                  break;
                case 'download_all':
                  await _downloadAllPlaylistTracks(playlist);
                  break;
                case 'cancel_download_all':
                  _cancelledBulkPlaylists.add(playlist.id);
                  _showSnack('다운로드 취소를 요청했습니다.');
                  break;
                case 'delete_playlist':
                  await _deletePlaylist(playlist);
                  break;
              }
            },
            child: _DockCircleSurface(
              size: 42,
              child: const Icon(
                Icons.more_vert,
                size: 24,
                color: replicaAccentColor,
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _addTrackToPlaylistFlow(
    TrackItem track, {
    bool fromNowPlaying = false,
  }) async {
    final gen = _sessionGeneration;
    List<PlaylistItem> readEligiblePlaylists() => _visiblePlaylists;

    var playlists = readEligiblePlaylists();
    final initialChecked = <String>{};
    final selectedIds = <String>{};
    final inspected = <String>{};
    final userToggledIds = <String>{};
    var dialogOpen = true;
    void Function(VoidCallback)? dialogSetState;

    void inspect(PlaylistItem pl) {
      if (!inspected.add(pl.id)) return;
      if (pl.tracks.any((t) => t.id == track.id)) {
        initialChecked.add(pl.id);
        selectedIds.add(pl.id);
      }
      if (pl.isRemote &&
          pl.tracks.isEmpty &&
          !_loadedRemotePlaylistIds.contains(pl.id) &&
          _webSession != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !dialogOpen) return;
          unawaited(
            _loadPlaylistTracks(pl).then((_) {
              if (!mounted || !dialogOpen || gen != _sessionGeneration) {
                return;
              }
              final refreshed = readEligiblePlaylists();
              PlaylistItem? updatedPl;
              for (final item in refreshed) {
                if (item.id == pl.id) {
                  updatedPl = item;
                  break;
                }
              }
              if (updatedPl == null) {
                return;
              }
              final contains = updatedPl.tracks.any((t) => t.id == track.id);
              dialogSetState?.call(() {
                playlists = refreshed;
                if (contains) {
                  initialChecked.add(pl.id);
                  if (!userToggledIds.contains(pl.id)) {
                    selectedIds.add(pl.id);
                  }
                }
              });
            }),
          );
        });
      }
    }

    final confirmed = await _showPaneWindow<bool>(
      fromNowPlaying: fromNowPlaying,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            dialogSetState = setDialogState;
            final theme = Theme.of(dialogContext);
            final isDark = theme.brightness == Brightness.dark;
            final pillColor = isDark
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.black.withValues(alpha: 0.06);
            return ReplicaWindowCard(
              key: const Key('add-to-playlist-dialog'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 10, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '저장 위치',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: ReplicaFontSize.sheetTitle,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '닫기',
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  playlists.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 28,
                          ),
                          child: Center(
                            child: Text(
                              '저장할 음악 재생목록이 없습니다.\n아래에서 새 음악 재생목록을 만들어 주세요.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        )
                      : Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemExtent:
                                (MediaQuery.textScalerOf(dialogContext)
                                                .scale(15.5) *
                                            1.45 +
                                        20.0)
                                    .clamp(64.0, double.infinity),
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: playlists.length,
                            itemBuilder: (_, index) {
                              final pl = playlists[index];
                              inspect(pl);
                              final checked = selectedIds.contains(pl.id);
                              return InkWell(
                                key: Key('playlist-check-row-${pl.id}'),
                                onTap: () {
                                  userToggledIds.add(pl.id);
                                  setDialogState(() {
                                    if (!selectedIds.remove(pl.id)) {
                                      selectedIds.add(pl.id);
                                    }
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      _CoverBox(
                                        color: pl.coverColor,
                                        size: 44,
                                        radius: 8,
                                        imageUrl:
                                            pl.tracks.isNotEmpty &&
                                                pl
                                                    .tracks
                                                    .first
                                                    .thumbnail
                                                    .isNotEmpty
                                            ? pl.tracks.first.thumbnail
                                            : pl.thumbnail,
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Text(
                                          _cachedDisplayPlaylistTitle(
                                            pl.remoteTitle,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        checked
                                            ? Icons.check_box_rounded
                                            : Icons
                                                  .check_box_outline_blank_rounded,
                                        key: Key('playlist-check-${pl.id}'),
                                        size: 24,
                                        color: checked
                                            ? replicaAccentColor
                                            : theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Material(
                      color: pillColor,
                      borderRadius: BorderRadius.circular(999),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('save-dialog-create-playlist'),
                        onTap: () async {
                          final beforeIds = playlists.map((p) => p.id).toSet();
                          await _showCreatePlaylistDialog(
                            dialogContext,
                            fromNowPlaying: fromNowPlaying,
                          );
                          if (!dialogOpen) {
                            return;
                          }
                          final refreshed = readEligiblePlaylists();
                          final newlyCreated = refreshed
                              .where((p) => !beforeIds.contains(p.id))
                              .toList();
                          setDialogState(() {
                            playlists = refreshed;
                            for (final created in newlyCreated) {
                              userToggledIds.add(created.id);
                              selectedIds.add(created.id);
                            }
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 20,
                                color: theme.colorScheme.onSurface,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '새 음악 재생목록',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  ReplicaWindowActionBar(
                    actions: [
                      ReplicaWindowAction(
                        label: '취소',
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                      ),
                      ReplicaWindowAction(
                        key: const Key('save-dialog-confirm'),
                        label: '완료',
                        foregroundColor: replicaAccentColor,
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    dialogOpen = false;
    dialogSetState = null;

    if (confirmed != true || !mounted || gen != _sessionGeneration) {
      return;
    }

    final addedIds = selectedIds.difference(initialChecked);
    final removedIds = initialChecked.difference(selectedIds);
    if (addedIds.isEmpty && removedIds.isEmpty) {
      return;
    }

    final byId = {for (final pl in readEligiblePlaylists()) pl.id: pl};
    var addedCount = 0;
    var removedCount = 0;
    final versionUpdates = <String, ({int ts, String title})>{};

    for (final pid in {...addedIds, ...removedIds}) {
      final pl = byId[pid];
      if (pl == null) {
        continue;
      }
      final newTs = nextPlaylistTimestamp(pl.updatedAt);
      versionUpdates[pid] = (
        ts: newTs,
        title: buildVersionedRemoteTitle(pl.remoteTitle, newTs),
      );
    }

    setState(() {
      _rawPlaylists = _rawPlaylists
          .map((item) {
            final bumped = versionUpdates[item.id];
            if (addedIds.contains(item.id) &&
                !item.tracks.any((t) => t.id == track.id)) {
              addedCount++;
              return item.copyWith(
                remoteTitle: bumped?.title ?? item.remoteTitle,
                updatedAt: bumped?.ts ?? item.updatedAt,
                tracks: [...item.tracks, track],
                thumbnail: item.thumbnail.isNotEmpty
                    ? item.thumbnail
                    : track.thumbnail,
              );
            }
            if (removedIds.contains(item.id)) {
              removedCount++;
              final remaining = item.tracks
                  .where((t) => t.id != track.id)
                  .toList(growable: false);
              return item.copyWith(
                remoteTitle: bumped?.title ?? item.remoteTitle,
                updatedAt: bumped?.ts ?? item.updatedAt,
                tracks: remaining,
                thumbnail: remaining.isNotEmpty
                    ? remaining.first.thumbnail
                    : '',
              );
            }
            return item;
          })
          .toList(growable: false);
    });
    await _saveCachedPlaylists();
    if (mounted) {
      if (addedCount > 0 && removedCount == 0) {
        _showSnack('음악 재생목록 $addedCount곳에 저장했습니다.');
      } else if (removedCount > 0 && addedCount == 0) {
        _showSnack('음악 재생목록 $removedCount곳에서 제외했습니다.');
      } else {
        _showSnack('음악 재생목록 저장 상태를 업데이트했습니다.');
      }
    }

    final syncTasks = <Future<void>>[];
    for (final pid in addedIds) {
      final pl = byId[pid];
      if (pl == null || !pl.isRemote || _webSession == null) {
        continue;
      }
      final bumped = versionUpdates[pid];
      syncTasks.add(() async {
        _beginPlaylistSync(pl.id);
        try {
          final res = await widget.core.invoke({
            'op': 'add_to_playlist',
            'playlist_id': pl.id,
            'video_id': track.id,
            if (bumped != null) 'new_remote_title': bumped.title,
            'session': _webSession,
          });
          final rawSvid = (res['set_video_id'] as String?)?.trim();
          if (rawSvid != null &&
              rawSvid.isNotEmpty &&
              mounted &&
              gen == _sessionGeneration) {
            setState(() {
              _rawPlaylists = _rawPlaylists
                  .map(
                    (item) => item.id == pl.id
                        ? item.copyWith(
                            tracks: item.tracks
                                .map(
                                  (t) => t.id == track.id
                                      ? t.copyWith(setVideoId: rawSvid)
                                      : t,
                                )
                                .toList(growable: false),
                          )
                        : item,
                  )
                  .toList(growable: false);
            });
          }
        } catch (_) {
          if (mounted && gen == _sessionGeneration) {
            setState(() {
              _rawPlaylists = _rawPlaylists
                  .map(
                    (item) => item.id == pl.id
                        ? item.copyWith(hasPendingLocalEdit: true)
                        : item,
                  )
                  .toList(growable: false);
            });
          }
        } finally {
          _endPlaylistSync(pl.id);
        }
      }());
    }
    for (final pid in removedIds) {
      final pl = byId[pid];
      if (pl == null || !pl.isRemote || _webSession == null) {
        continue;
      }
      final bumped = versionUpdates[pid];
      TrackItem? existingTrack;
      for (final t in pl.tracks) {
        if (t.id == track.id) {
          existingTrack = t;
          break;
        }
      }
      syncTasks.add(() async {
        _beginPlaylistSync(pl.id);
        try {
          await widget.core.invoke({
            'op': 'remove_from_playlist',
            'playlist_id': pl.id,
            'video_id': track.id,
            if (existingTrack?.setVideoId != null)
              'set_video_id': existingTrack!.setVideoId,
            if (bumped != null) 'new_remote_title': bumped.title,
            'session': _webSession,
          });
        } catch (_) {
          if (mounted && gen == _sessionGeneration) {
            setState(() {
              _rawPlaylists = _rawPlaylists
                  .map(
                    (item) => item.id == pl.id
                        ? item.copyWith(hasPendingLocalEdit: true)
                        : item,
                  )
                  .toList(growable: false);
            });
          }
        } finally {
          _endPlaylistSync(pl.id);
        }
      }());
    }
    if (syncTasks.isNotEmpty) {
      await Future.wait(syncTasks);
      if (mounted && gen == _sessionGeneration) {
        await _saveCachedPlaylists();
      }
    }
  }

  Future<void> _showCreatePlaylistDialog(
    BuildContext context, {
    bool fromNowPlaying = false,
  }) async {
    final gen = _sessionGeneration;
    final created = await _showPaneWindow<String>(
      fromNowPlaying: fromNowPlaying,
      builder: (_) => const _CreatePlaylistWindow(),
    );
    if (created == null ||
        created.trim().isEmpty ||
        !mounted ||
        gen != _sessionGeneration) {
      return;
    }
    final remoteTitle = widget.core.toRemotePlaylistTitle(created);
    if (remoteTitle == null || isHistoryRemoteTitle(remoteTitle)) {
      _showSnack('올바른 음악 재생목록 이름을 입력하세요.');
      return;
    }
    if (_webSession != null) {
      try {
        final data = await widget.core.invoke({
          'op': 'create_playlist',
          'title': created,
          'session': _webSession,
        });
        final item = PlaylistItem.fromCoreJson(
          (data['playlist'] as Map<String, dynamic>?) ?? const {},
        );
        if (!mounted || gen != _sessionGeneration) {
          return;
        }
        setState(() {
          _rawPlaylists = [item, ..._rawPlaylists];
        });
        await _saveCachedPlaylists();
        _showSnack(
          'YouTube에 "${widget.core.toDisplayPlaylistTitle(item.remoteTitle)}" 음악 재생목록을 만들었습니다.',
        );
        return;
      } catch (e) {
        if (mounted && gen == _sessionGeneration) {
          _showSnack(
            '원격 생성 실패: ${e.toString().replaceFirst('Exception: ', '')}',
          );
        }
        return;
      }
    }
    final createdTs = nextPlaylistTimestamp(0);
    final versionedTitle = buildVersionedRemoteTitle(created, createdTs);
    final newItem = PlaylistItem(
      id: 'pl-${DateTime.now().microsecondsSinceEpoch}',
      remoteTitle: versionedTitle,
      owner: '로컬',
      description: '새로 만든 Replica 음악 재생목록',
      coverColor: const Color(0xFF27272A),
      tracks: const [],
      updatedAt: createdTs,
    );
    setState(() {
      _rawPlaylists = [newItem, ..._rawPlaylists];
    });
    await _saveCachedPlaylists();
    _showSnack(
      '"${widget.core.toDisplayPlaylistTitle(newItem.remoteTitle)}" 음악 재생목록을 만들었습니다.',
    );
  }

  Future<void> _checkForUpdates({required bool silentIfUpToDate}) async {
    if (_isCheckingUpdate || !widget.core.isNativeLoaded) {
      return;
    }
    setState(() => _isCheckingUpdate = true);
    UpdateInfo? update;
    try {
      final data = await widget.core.invoke({
        'op': 'check_update',
        'current_version': _env.version,
      });
      update = UpdateInfo.fromJson(
        (data['update'] as Map<String, dynamic>?) ?? const {},
      );
    } catch (e) {
      if (!silentIfUpToDate) {
        _showSnack(
          '업데이트 확인 실패: ${e.toString().replaceFirst('Exception: ', '')}',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingUpdate = false);
      }
    }
    if (!mounted || update == null) {
      return;
    }
    if (update.updateAvailable && update.assetUrl != null) {
      await _promptUpdateDialog(update);
    } else if (!silentIfUpToDate) {
      _showSnack('현재 최신 버전(v${update.currentVersion})을 사용 중입니다.');
    }
  }

  Future<void> _promptUpdateDialog(UpdateInfo update) async {
    final confirmed = await _showPaneWindow<bool>(
      fromNowPlaying: false,
      builder: (ctx) {
        return ReplicaActionWindow(
          key: const Key('update-available-dialog'),
          title: Text('새 버전 v${update.latestVersion} 출시'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '현재 버전 v${update.currentVersion} → v${update.latestVersion}',
              ),
              if (update.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(update.releaseNotes),
              ],
              const SizedBox(height: 12),
              const Text('지금 업데이트를 다운로드하고 설치할까요?'),
            ],
          ),
          actions: _settingsWindowActions(
            ctx,
            () => Navigator.of(ctx).pop(true),
            confirmKey: const Key('update-confirm-button'),
          ),
        );
      },
    );
    if (confirmed == true) {
      await _performUpdateInstall(update);
    }
  }

  Future<void> _performUpdateInstall(UpdateInfo update) async {
    final assetUrl = update.assetUrl;
    if (assetUrl == null || _isUpdatingApp) {
      return;
    }
    if (_env.cacheDir.isEmpty) {
      _showSnack('업데이트 캐시 경로를 찾지 못했습니다.');
      return;
    }
    setState(() => _isUpdatingApp = true);
    final progressNotifier = ValueNotifier<UpdateDownloadProgress>(
      UpdateDownloadProgress(
        downloadedBytes: 0,
        totalBytes: update.assetSize ?? 0,
      ),
    );
    Timer? progressTimer;

    void stopProgressPolling() {
      progressTimer?.cancel();
      progressTimer = null;
    }

    String formatMb(int bytes) =>
        '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

    final dialogContext = _navigatorKey.currentContext;
    var progressDialogShown = false;
    var cancelled = false;

    void closeProgressDialog() {
      stopProgressPolling();
      if (progressDialogShown) {
        progressDialogShown = false;
        _navigatorKey.currentState?.maybePop();
      }
    }

    void cancelUpdate({required bool popDialog}) {
      if (cancelled) {
        return;
      }
      cancelled = true;
      stopProgressPolling();
      widget.core.cancelUpdateDownload();
      if (popDialog) {
        closeProgressDialog();
      } else {
        progressDialogShown = false;
      }
      if (mounted) {
        _showSnack('업데이트 다운로드를 취소했습니다.');
      }
    }

    if (dialogContext != null) {
      progressDialogShown = true;
      unawaited(
        _showPaneWindow<void>(
          fromNowPlaying: false,
          barrierDismissible: true,
          builder: (ctx) {
            final theme = Theme.of(ctx);
            return PopScope(
              canPop: true,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop && progressDialogShown) {
                  cancelUpdate(popDialog: false);
                }
              },
              child: ReplicaActionWindow(
                key: const Key('update-progress-dialog'),
                title: Text('v${update.latestVersion} 업데이트'),
                content: ValueListenableBuilder<UpdateDownloadProgress>(
                  valueListenable: progressNotifier,
                  builder: (_, progress, _) {
                    final effectiveTotal = progress.totalBytes > 0
                        ? progress.totalBytes
                        : (update.assetSize ?? 0);
                    final ratio = effectiveTotal > 0
                        ? (progress.downloadedBytes / effectiveTotal).clamp(
                            0.0,
                            1.0,
                          )
                        : 0.0;
                    final percent = (ratio * 100).floor();
                    final isVerifying =
                        effectiveTotal > 0 &&
                        progress.downloadedBytes >= effectiveTotal;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isVerifying
                              ? '다운로드 완료 · 설치 파일을 준비하고 있습니다...'
                              : '업데이트 파일을 다운로드하고 있습니다...',
                        ),
                        const SizedBox(height: 16),
                        LinearProgressIndicator(
                          key: const Key('update-progress-bar'),
                          value: ratio,
                          minHeight: 6,
                          color: replicaAccentColor,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '$percent%',
                              key: const Key('update-progress-percent'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (effectiveTotal > 0)
                              Text(
                                '${formatMb(progress.downloadedBytes)} / ${formatMb(effectiveTotal)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                actions: _settingsWindowActions(
                  ctx,
                  null,
                  onCancel: () => cancelUpdate(popDialog: true),
                  cancelKey: const Key('update-cancel-button'),
                ),
              ),
            );
          },
        ),
      );
    }

    progressTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      final latest = widget.core.readUpdateDownloadProgress();
      final total = latest.totalBytes > 0
          ? latest.totalBytes
          : (update.assetSize ?? 0);
      if (latest.downloadedBytes != progressNotifier.value.downloadedBytes ||
          total != progressNotifier.value.totalBytes) {
        progressNotifier.value = UpdateDownloadProgress(
          downloadedBytes: latest.downloadedBytes,
          totalBytes: total,
        );
      }
    });

    try {
      final data = await widget.core.invoke({
        'op': 'download_update',
        'asset_url': assetUrl,
        if (update.sha256 != null) 'sha256': update.sha256,
        'cache_dir': _env.cacheDir,
      });
      if (cancelled) {
        return;
      }
      final downloaded =
          (data['downloaded'] as Map<String, dynamic>?) ?? const {};
      final apkPath = downloaded['path'] as String?;
      if (apkPath == null || apkPath.isEmpty) {
        throw Exception('다운로드된 APK 경로가 없습니다.');
      }
      final canInstall = await _adapters.canInstallPackages();
      closeProgressDialog();
      if (!canInstall) {
        _showSnack('알 수 없는 앱 설치 권한을 허용한 뒤 다시 시도하세요.');
        await _adapters.openInstallPermissionSettings();
        return;
      }
      await _adapters.installApk(apkPath);
    } catch (e) {
      closeProgressDialog();
      if (!cancelled) {
        _showSnack('업데이트 실패: ${e.toString().replaceFirst('Exception: ', '')}');
      }
    } finally {
      closeProgressDialog();
      progressNotifier.dispose();
      if (mounted) {
        setState(() => _isUpdatingApp = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialUiReady) return const SizedBox.shrink();
    return MaterialApp(
      title: 'Replica',
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: _themeMode,
      builder: (_, child) => VideoAppearance(
        radius: _thumbnailRadius.toDouble(),
        watchedPercentsListenable: _videoWatchedPercents,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child!,
            if (_inSystemPip && _video != null)
              Positioned.fill(
                key: const Key('system-pip-video-overlay'),
                child: ColoredBox(
                  color: Colors.black,
                  child: InlineVideoMirror(
                    session: _video!,
                    fallback: const ColoredBox(color: Colors.black),
                  ),
                ),
              ),
          ],
        ),
      ),
      home: LayoutBuilder(
        builder: (context, constraints) {
          final isWideLandscape =
              constraints.maxWidth >= 600 &&
              constraints.maxWidth > constraints.maxHeight;
          final splitCenterGap = _splitDividerGap;
          final isSplitMode = _isSplitLayout(MediaQuery.sizeOf(context));
          final halfWidth = constraints.maxWidth / 2;
          const nowPlayingSplitRadius = 5.0;

          final video = _video;
          final showVideoWindow =
              video != null &&
              !_videoFullscreen &&
              !_inSystemPip &&
              (isSplitMode
                  ? _preferredMedia == _MediaWindow.video
                  : _videoExpanded);
          final canExit =
              !_videoFullscreen &&
              _channelStackFor(_tabIndex).isEmpty &&
              (isSplitMode || (!_isNowPlayingOpen && !showVideoWindow)) &&
              !_isEditingPlaylist &&
              _selectedPlaylistId == null &&
              _selectedMusicPlaylist == null &&
              !_showAllPlaylists &&
              _tabIndex == 1;

          Widget buildWorkspace() => Column(
            key: _workspaceKey,
            children: [
              if (_isUpdatingApp)
                SafeArea(
                  bottom: false,
                  child: const LinearProgressIndicator(
                    minHeight: 2,
                    color: replicaAccentColor,
                  ),
                ),
              Expanded(
                child: RetainedTabView(
                  index: _tabIndex,
                  builders: [
                    (context) => _buildMyPageNavigator(context),
                    (context) =>
                        _buildLibraryNavigator(context, _visiblePlaylists),
                    (context) => _wrapWithChannelNavigator(
                      context,
                      tabIndex: 2,
                      rootKey: 'search-root',
                      root: SafeArea(
                        bottom: false,
                        child: _buildSearchPane(context),
                      ),
                    ),
                    (context) => _wrapWithChannelNavigator(
                      context,
                      tabIndex: 3,
                      rootKey: 'home-root',
                      root: SafeArea(
                        bottom: false,
                        child: _buildHomePane(context),
                      ),
                    ),
                    (context) => _wrapWithChannelNavigator(
                      context,
                      tabIndex: 4,
                      rootKey: 'subscriptions-root',
                      root: SafeArea(
                        bottom: false,
                        child: _buildSubscriptionsPane(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          return PopScope(
            canPop: canExit,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) {
                return;
              }
              if (_videoFullscreen) {
                _setVideoFullscreen(false);
              } else if (showVideoWindow && video.dismissPanel != null) {
                video.dismissPanel!();
              } else if (!isSplitMode && showVideoWindow) {
                _minimizeVideoWindow();
              } else if (!isSplitMode && _isNowPlayingOpen) {
                _closeNowPlayingSheet();
              } else if (_channelStackFor(_tabIndex).isNotEmpty) {
                _popChannel(_tabIndex);
              } else if (_tabIndex == 4 && _showAllSubscriptions) {
                setState(() => _showAllSubscriptions = false);
              } else if (_tabIndex == 4 &&
                  _selectedSubscriptionChannel != null) {
                setState(() => _selectedSubscriptionChannel = null);
              } else if (_tabIndex == 0 && _settingsSection != null) {
                setState(() => _settingsSection = null);
              } else if (_tabIndex == 0 && _showSettings) {
                setState(() => _showSettings = false);
              } else if (_tabIndex == 0 && _showWatchHistory) {
                setState(() => _showWatchHistory = false);
              } else if (_tabIndex == 0 && _selectedAccountPlaylist != null) {
                _closeAccountPlaylist();
              } else if (_tabIndex != 1) {
                _selectTab(1);
              } else if (_selectedMusicPlaylist != null) {
                _closeMusicPlaylist();
              } else if (_isEditingPlaylist) {
                _cancelPlaylistEditMode();
              } else if (_selectedPlaylistId != null) {
                setState(() => _selectedPlaylistId = null);
              } else if (_showAllPlaylists) {
                setState(() => _showAllPlaylists = false);
              }
            },
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  if (isSplitMode)
                    Builder(
                      builder: (context) {
                        double splitTravel() =>
                            (constraints.maxWidth -
                                    _effectiveSplitWorkspaceWidth(
                                      constraints.maxWidth,
                                    ))
                                .clamp(120.0, double.infinity);
                        late final splitPipDock = _buildMediaDock(
                          context,
                          split: true,
                          showVideoWindow: false,
                          forceMirrorSurface: true,
                        );
                        late final splitMusicDock = _buildMediaDock(
                          context,
                          split: true,
                          showVideoWindow: true,
                        );
                        final splitWorkspacePane = ClipRRect(
                          borderRadius: BorderRadius.circular(
                            nowPlayingSplitRadius,
                          ),
                          child: RepaintBoundary(
                            child: ColoredBox(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              child: Stack(
                                children: [
                                  Positioned.fill(child: buildWorkspace()),
                                  Positioned(
                                    left: _dockHorizontalMargin,
                                    right: _dockHorizontalMargin,
                                    bottom: 0,
                                    child: MediaWorkspaceDock(
                                      toast: _toastMessage == null
                                          ? null
                                          : _buildFloatingToast(
                                              context,
                                              _toastMessage!,
                                            ),
                                      media: AnimatedBuilder(
                                        animation: _splitMediaController,
                                        builder: (context, _) {
                                          final t = _splitMediaController.value;
                                          final transitioning =
                                              video != null &&
                                              !_videoFullscreen &&
                                              !_inSystemPip &&
                                              t > 0.001 &&
                                              t < 0.999;
                                          if (!transitioning) {
                                            return _buildMediaDock(
                                              context,
                                              split: true,
                                              showVideoWindow: showVideoWindow,
                                            );
                                          }
                                          final pipDock = FractionalTranslation(
                                            translation: Offset(0, t * 1.35),
                                            child: splitPipDock,
                                          );
                                          final musicDock =
                                              FractionalTranslation(
                                                translation: Offset(
                                                  0,
                                                  (1.0 - t) * 1.35,
                                                ),
                                                child: splitMusicDock,
                                              );
                                          return ClipRect(
                                            child: Stack(
                                              alignment: Alignment.bottomCenter,
                                              children: _splitTransitionToVideo
                                                  ? [pipDock, musicDock]
                                                  : [musicDock, pipDock],
                                            ),
                                          );
                                        },
                                      ),
                                      navigation: _slideDock(
                                        _tabIndex == 1 && _isEditingPlaylist
                                            ? _buildPlaylistEditDock(context)
                                            : _buildBottomNavStrip(
                                                context,
                                                onHorizontalDragStart: () {
                                                  _splitSwapStartValue =
                                                      _splitSwapController
                                                          .value;
                                                },
                                                onHorizontalDragUpdate: (dx) {
                                                  final start =
                                                      _splitSwapStartValue ??
                                                      (_nowPlayingOnRight
                                                          ? 1.0
                                                          : 0.0);
                                                  _splitSwapController.value =
                                                      (start -
                                                              dx /
                                                                  splitTravel())
                                                          .clamp(0.0, 1.0);
                                                },
                                                onHorizontalDragEnd:
                                                    (distance, velocity) {
                                                      final start =
                                                          _splitSwapStartValue ??
                                                          (_nowPlayingOnRight
                                                              ? 1.0
                                                              : 0.0);
                                                      _splitSwapStartValue =
                                                          null;
                                                      final startRight =
                                                          start >= 0.5;
                                                      final movedEnough =
                                                          (_splitSwapController
                                                                      .value -
                                                                  (startRight
                                                                      ? 1.0
                                                                      : 0.0))
                                                              .abs() >
                                                          0.22;
                                                      final flickedRight =
                                                          velocity >= 220 &&
                                                          startRight;
                                                      final flickedLeft =
                                                          velocity <= -220 &&
                                                          !startRight;
                                                      final targetRight =
                                                          (movedEnough ||
                                                              flickedRight ||
                                                              flickedLeft)
                                                          ? !startRight
                                                          : startRight;
                                                      unawaited(
                                                        _setNowPlayingOnRight(
                                                          targetRight,
                                                        ),
                                                      );
                                                    },
                                              ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                        late final videoPane = RepaintBoundary(
                          child: _buildVideoWindow(
                            context,
                            video!,
                            presentation: PlaybackPresentation.split,
                          ),
                        );
                        late final musicPane = RepaintBoundary(
                          child: _buildMusicPlaybackPane(
                            context,
                            presentation: PlaybackPresentation.split,
                          ),
                        );
                        final splitPlayerPane = ClipRRect(
                          borderRadius: BorderRadius.circular(
                            nowPlayingSplitRadius,
                          ),
                          child: AnimatedBuilder(
                            animation: _splitMediaController,
                            builder: (context, _) {
                              final t = _splitMediaController.value;
                              final transitioning =
                                  video != null &&
                                  !_videoFullscreen &&
                                  !_inSystemPip &&
                                  t > 0.001 &&
                                  t < 0.999;
                              if (!transitioning) {
                                return showVideoWindow ? videoPane : musicPane;
                              }
                              if (_splitTransitionToVideo) {
                                return Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    FractionalTranslation(
                                      translation: Offset(0, t * 0.35),
                                      child: musicPane,
                                    ),
                                    FractionalTranslation(
                                      translation: Offset(0, 1.0 - t),
                                      child: videoPane,
                                    ),
                                  ],
                                );
                              }
                              final progress = 1.0 - t;
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  FractionalTranslation(
                                    translation: Offset(0, progress * 0.35),
                                    child: videoPane,
                                  ),
                                  FractionalTranslation(
                                    translation: Offset(0, 1.0 - progress),
                                    child: musicPane,
                                  ),
                                ],
                              );
                            },
                          ),
                        );
                        return AnimatedBuilder(
                          animation: _splitSwapController,
                          builder: (context, _) {
                            final splitWorkspaceWidth =
                                _effectiveSplitWorkspaceWidth(
                                  constraints.maxWidth,
                                );
                            final splitPlayerWidth =
                                constraints.maxWidth -
                                splitCenterGap -
                                splitWorkspaceWidth;
                            final t = _splitSwapController.value;
                            final workspaceLeft = ui.lerpDouble(
                              splitPlayerWidth + splitCenterGap,
                              0.0,
                              t,
                            )!;
                            final playerLeft = ui.lerpDouble(
                              0.0,
                              splitWorkspaceWidth + splitCenterGap,
                              t,
                            )!;
                            return Stack(
                              children: [
                                Positioned(
                                  top: 0,
                                  bottom: 0,
                                  left: 0,
                                  width: splitWorkspaceWidth,
                                  child: Transform.translate(
                                    offset: Offset(workspaceLeft, 0),
                                    child: ReplicaWindowScope(
                                      resolveInsets: (ctx) => _paneWindowInsets(
                                        ctx,
                                        fromNowPlaying: false,
                                      ),
                                      child: splitWorkspacePane,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 0,
                                  bottom: 0,
                                  left: 0,
                                  width: splitPlayerWidth,
                                  child: Transform.translate(
                                    offset: Offset(playerLeft, 0),
                                    child: KeyedSubtree(
                                      key: const Key(
                                        'unfolded-now-playing-pane',
                                      ),
                                      child: ReplicaWindowScope(
                                        resolveInsets: (ctx) =>
                                            _paneWindowInsets(
                                              ctx,
                                              fromNowPlaying: true,
                                            ),
                                        child: splitPlayerPane,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    )
                  else
                    Builder(
                      builder: (context) {
                        return Stack(
                          children: [
                            Positioned.fill(
                              child: RepaintBoundary(child: buildWorkspace()),
                            ),
                            if (isWideLandscape) ...[
                              Positioned(
                                left: _dockHorizontalMargin,
                                width: (halfWidth - _dockHorizontalMargin * 2)
                                    .clamp(120.0, 800.0),
                                bottom: 0,
                                child: MediaWorkspaceDock(
                                  toast: _toastMessage == null
                                      ? null
                                      : _buildFloatingToast(
                                          context,
                                          _toastMessage!,
                                        ),
                                  navigation: _slideDock(
                                    _tabIndex == 1 && _isEditingPlaylist
                                        ? _buildPlaylistEditDock(context)
                                        : _buildBottomNavStrip(context),
                                  ),
                                ),
                              ),
                              Positioned(
                                left: halfWidth + _dockHorizontalMargin,
                                width: (halfWidth - _dockHorizontalMargin * 2)
                                    .clamp(120.0, 800.0),
                                bottom: 0,
                                child: MediaWorkspaceDock(
                                  media: ValueListenableBuilder<bool>(
                                    valueListenable: _videoOverlayMounted,
                                    builder:
                                        (context, videoOverlayVisible, _) =>
                                            _buildMediaDock(
                                              context,
                                              showVideoWindow:
                                                  videoOverlayVisible,
                                              aboveTabs: false,
                                              showEmptyMusic:
                                                  !_musicDockDismissed &&
                                                  !_isEditingPlaylist,
                                            ),
                                  ),
                                ),
                              ),
                            ] else
                              Positioned(
                                left: _dockHorizontalMargin,
                                right: _dockHorizontalMargin,
                                bottom: 0,
                                child: MediaWorkspaceDock(
                                  toast: _toastMessage == null
                                      ? null
                                      : _buildFloatingToast(
                                          context,
                                          _toastMessage!,
                                        ),
                                  media: ValueListenableBuilder<bool>(
                                    valueListenable: _videoOverlayMounted,
                                    builder:
                                        (context, videoOverlayVisible, _) =>
                                            _buildMediaDock(
                                              context,
                                              showVideoWindow:
                                                  videoOverlayVisible,
                                            ),
                                  ),
                                  navigation: _slideDock(
                                    _tabIndex == 1 && _isEditingPlaylist
                                        ? _buildPlaylistEditDock(context)
                                        : _buildBottomNavStrip(context),
                                  ),
                                ),
                              ),
                            ValueListenableBuilder<bool>(
                              valueListenable: _videoOverlayMounted,
                              builder: (context, visible, _) {
                                if (!visible ||
                                    video == null ||
                                    _videoFullscreen ||
                                    _inSystemPip) {
                                  return const SizedBox.shrink();
                                }
                                return Positioned.fill(
                                  child: AnimatedBuilder(
                                    animation: _videoSheetController,
                                    child: BlockSemantics(
                                      child: RepaintBoundary(
                                        child: _buildVideoWindow(
                                          context,
                                          video,
                                          presentation:
                                              PlaybackPresentation.single,
                                        ),
                                      ),
                                    ),
                                    builder: (context, cachedChild) =>
                                        FractionalTranslation(
                                          translation: Offset(
                                            0,
                                            1.0 - _videoSheetController.value,
                                          ),
                                          child: cachedChild,
                                        ),
                                  ),
                                );
                              },
                            ),
                            ValueListenableBuilder<bool>(
                              valueListenable: _musicOverlayMounted,
                              builder: (context, visible, _) {
                                if (!visible) {
                                  return const SizedBox.shrink();
                                }
                                return Positioned.fill(
                                  child: AnimatedBuilder(
                                    animation: _nowPlayingSheetController,
                                    child: RepaintBoundary(
                                      child: _buildMusicPlaybackPane(
                                        context,
                                        presentation:
                                            PlaybackPresentation.single,
                                      ),
                                    ),
                                    builder: (context, cachedChild) =>
                                        FractionalTranslation(
                                          key: const Key(
                                            'fullscreen-now-playing-overlay',
                                          ),
                                          translation: Offset(
                                            0,
                                            1.0 -
                                                _nowPlayingSheetController
                                                    .value,
                                          ),
                                          child: cachedChild,
                                        ),
                                  ),
                                );
                              },
                            ),
                          ],
                        );
                      },
                    ),
                  if (_inSystemPip && video != null)
                    Positioned.fill(
                      key: const Key('system-pip-video'),
                      child: ColoredBox(
                        color: Colors.black,
                        child: InlineVideoSurface(
                          key: _videoSurfaceKey,
                          session: video,
                        ),
                      ),
                    )
                  else if (_videoFullscreen && video != null)
                    BlockSemantics(
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey('fullscreen-enter-${video.track.id}'),
                        tween: Tween<double>(begin: 0.94, end: 1.0),
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        builder: (context, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: ColoredBox(
                          color: Colors.black,
                          child: ReplicaWindowScope(
                            resolveInsets: (_) => EdgeInsets.zero,
                            child: VideoPlayerViewport(
                              key: const Key('fullscreen-video'),
                              session: video,
                              surface: InlineVideoSurface(
                                key: _videoSurfaceKey,
                                session: video,
                              ),
                              fullscreen: true,
                              onMinimize: _minimizeVideoWindow,
                              onSwipeDown: () => _setVideoFullscreen(false),
                              onFullscreen: () => _setVideoFullscreen(false),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static const double _dockHeight = 52;
  static const double _dockHorizontalMargin = 8;

  bool get _hasMusicDock => _activeTrack != null && !_musicDockDismissed;

  ({double min, double max}) _pipWidthLimits(
    double width, {
    required bool music,
  }) {
    final halfWidth = (width - 8) / 2;
    final maxWithMusic = (width - 8 - _musicDockMinWidth).clamp(110.0, width);
    final min = music && maxWithMusic < halfWidth ? maxWithMusic : halfWidth;
    return (min: min, max: music ? maxWithMusic.clamp(min, width) : width);
  }

  double _dockBottomPadding(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final split = _isSplitLayout(size);
    final showVideoWindow = split
        ? _preferredMedia == _MediaWindow.video
        : _videoExpanded;
    if (_video != null && !showVideoWindow) {
      final sideBySide =
          !split && size.width >= 600 && size.width > size.height;
      final dockWidth = split
          ? _effectiveSplitWorkspaceWidth(size.width)
          : sideBySide
          ? size.width / 2
          : size.width;
      final limits = _pipWidthLimits(
        dockWidth - _dockHorizontalMargin * 2,
        music: _hasMusicDock && !split,
      );
      final pipWidth = (_pipSize.width ?? limits.min).clamp(
        limits.min,
        limits.max,
      );
      final mediaHeight = (pipWidth * 9 / 16).clamp(_dockHeight, 420.0);
      return (sideBySide ? 35 : 92) + mediaHeight;
    }
    return _hasMusicDock && (!split || showVideoWindow) ? 146 : 86;
  }

  Widget _animateDismissDock({
    required Widget child,
    required AnimationController controller,
    required double travel,
  }) => AnimatedBuilder(
    animation: controller,
    child: child,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, travel * controller.value),
      child: child,
    ),
  );

  Widget _animateMediaDock(
    BuildContext context, {
    required Widget child,
    required AnimationController controller,
    required double height,
    required bool aboveTabs,
  }) => AnimatedBuilder(
    animation: controller,
    child: child,
    builder: (context, child) {
      final travel =
          height +
          (aboveTabs ? _dockHeight + 16 : 0) +
          MediaQuery.viewPaddingOf(context).bottom +
          24;
      return IgnorePointer(
        ignoring: controller.value > .05,
        child: Transform.translate(
          offset: Offset(0, travel * controller.value),
          child: child,
        ),
      );
    },
  );

  Widget _buildMediaDock(
    BuildContext context, {
    bool split = false,
    required bool showVideoWindow,
    bool showEmptyMusic = false,
    bool aboveTabs = true,
    bool forceMirrorSurface = false,
  }) {
    final video = (split && showVideoWindow) || _videoFullscreen || _inSystemPip
        ? null
        : _video;
    final isEditing = _tabIndex == 1 && _isEditingPlaylist;
    final music =
        _hasMusicDock &&
        (!split || showVideoWindow) &&
        (_video != null || !isEditing);
    if (!music && video == null && !showEmptyMusic) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(bottom: aboveTabs ? 5 : 0),
      child: ListenableBuilder(
        listenable: _pipSize,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final limits = _pipWidthLimits(constraints.maxWidth, music: music);
            final minPipWidth = limits.min;
            final maxPipWidth = limits.max;
            final pipWidth = (_pipSize.width ?? minPipWidth).clamp(
              minPipWidth,
              maxPipWidth,
            );
            final musicWidth = _musicDockMinWidth.clamp(
              0.0,
              constraints.maxWidth,
            );
            final swapTravel = (constraints.maxWidth - pipWidth).clamp(
              60.0,
              double.infinity,
            );

            void onMediaDragStart() {
              _mediaSwapStartValue = _mediaSwapController.value;
            }

            void onMediaDragUpdate(double dx, {required bool fromVideo}) {
              final start = _mediaSwapStartValue ?? (_videoOnLeft ? 0.0 : 1.0);
              final signedDx = fromVideo ? dx : -dx;
              _mediaSwapController.value = (start + signedDx / swapTravel)
                  .clamp(0.0, 1.0);
            }

            void onMediaDragEnd(
              double distance,
              double velocity, {
              required bool fromVideo,
            }) {
              final start = _mediaSwapStartValue ?? (_videoOnLeft ? 0.0 : 1.0);
              _mediaSwapStartValue = null;
              final startOnLeft = start < 0.5;
              final signedVelocity = fromVideo ? velocity : -velocity;
              final movedEnough =
                  (_mediaSwapController.value - (startOnLeft ? 0.0 : 1.0))
                      .abs() >
                  0.22;
              final flickedToRight = signedVelocity >= 220 && startOnLeft;
              final flickedToLeft = signedVelocity <= -220 && !startOnLeft;
              final nextOnLeft =
                  (movedEnough || flickedToRight || flickedToLeft)
                  ? !startOnLeft
                  : startOnLeft;
              if (nextOnLeft != _videoOnLeft) {
                setState(() => _videoOnLeft = nextOnLeft);
              }
              unawaited(
                _mediaSwapController.animateTo(
                  nextOnLeft ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                ),
              );
            }

            final bottomClearance =
                (aboveTabs ? _dockHeight + 16 : 0) +
                MediaQuery.viewPaddingOf(context).bottom +
                24;
            final musicDismissTravel = _dockHeight + bottomClearance;
            Widget musicDock = _animateDismissDock(
              controller: _musicDismissController,
              travel: musicDismissTravel,
              child: RepaintBoundary(
                child: _buildMiniPlayerCard(
                  context,
                  compact: video != null,
                  split: split,
                  dismissTravel: musicDismissTravel,
                  onHorizontalDragStart: video == null
                      ? null
                      : onMediaDragStart,
                  onHorizontalDragUpdate: video == null
                      ? null
                      : (dx) => onMediaDragUpdate(dx, fromVideo: false),
                  onHorizontalDragEnd: video == null
                      ? null
                      : (distance, velocity) => onMediaDragEnd(
                          distance,
                          velocity,
                          fromVideo: false,
                        ),
                ),
              ),
            );
            if (!split) {
              musicDock = _animateMediaDock(
                context,
                child: musicDock,
                controller: _nowPlayingSheetController,
                height: _dockHeight,
                aboveTabs: aboveTabs,
              );
            }
            if (video == null) return musicDock;

            final pipDismissTravel = (pipWidth * 9 / 16) + bottomClearance;
            final pipSurface = (showVideoWindow || forceMirrorSurface)
                ? InlineVideoMirror(
                    session: video,
                    fallback: CachedCoverImage(
                      imageUrl: video.track.thumbnail,
                      fit: BoxFit.cover,
                      fallback: ColoredBox(color: video.track.coverColor),
                    ),
                  )
                : InlineVideoSurface(key: _videoSurfaceKey, session: video);
            Widget pip = _animateDismissDock(
              controller: _pipDismissController,
              travel: pipDismissTravel,
              child: RepaintBoundary(
                child: _VideoPictureInPicture(
                  session: video,
                  surface: pipSurface,
                  onOpen: _openVideoWindow,
                  onClose: _closeVideo,
                  onSwipe: null,
                  onHorizontalDragStart: music ? onMediaDragStart : null,
                  onHorizontalDragUpdate: music
                      ? (dx) => onMediaDragUpdate(dx, fromVideo: true)
                      : null,
                  onHorizontalDragEnd: music
                      ? (distance, velocity) =>
                            onMediaDragEnd(distance, velocity, fromVideo: true)
                      : null,
                  onPinchStart: () {
                    _pipDismissController.value = 0.0;
                    _pipSize.begin(pipWidth);
                  },
                  onPinchUpdate: (scale) => _pipSize.update(
                    scale,
                    min: minPipWidth,
                    max: maxPipWidth,
                  ),
                  onPinchEnd: () {
                    _pipSize.end();
                    setState(() {});
                  },
                  onDragOpenUpdate: (dy) {
                    if (dy <= 0) {
                      _pipDismissController.value = 0.0;
                      return;
                    }
                    _pipDismissController.value = (dy / pipDismissTravel).clamp(
                      0.0,
                      1.0,
                    );
                  },
                  onDragOpenEnd: (distance, velocity) {
                    if (_pipDismissController.value >= 0.35 ||
                        distance >= 48 ||
                        velocity >= 320) {
                      unawaited(
                        _pipDismissController
                            .animateTo(
                              1.0,
                              duration: const Duration(milliseconds: 160),
                              curve: Curves.easeInCubic,
                            )
                            .then((_) {
                              if (!mounted) return;
                              _pipDismissController.value = 0.0;
                              _closeVideo();
                            }),
                      );
                    } else if (_pipDismissController.value > 0.0) {
                      unawaited(
                        _pipDismissController.animateTo(
                          0.0,
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                        ),
                      );
                    }
                  },
                ),
              ),
            );
            if (!split) {
              pip = _animateMediaDock(
                context,
                child: pip,
                controller: _videoSheetController,
                height: pipWidth * 9 / 16,
                aboveTabs: aboveTabs,
              );
            }
            if (!music) {
              return Align(
                alignment: Alignment.bottomRight,
                child: SizedBox(width: pipWidth, child: pip),
              );
            }
            return SizedBox(
              height: (pipWidth * 9 / 16).clamp(_dockHeight, double.infinity),
              child: AnimatedBuilder(
                animation: _mediaSwapController,
                builder: (context, _) {
                  final t = _mediaSwapController.value;
                  final pipLeft = ui.lerpDouble(
                    0.0,
                    constraints.maxWidth - pipWidth,
                    t,
                  )!;
                  final musicLeft = ui.lerpDouble(
                    constraints.maxWidth - musicWidth,
                    0.0,
                    t,
                  )!;
                  return Stack(
                    key: const Key('paired-media-dock'),
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 0,
                        width: musicWidth,
                        bottom: 0,
                        child: Transform.translate(
                          offset: Offset(musicLeft, 0),
                          child: KeyedSubtree(
                            key: const Key('paired-music-position'),
                            child: musicDock,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        width: pipWidth,
                        bottom: 0,
                        child: Transform.translate(
                          offset: Offset(pipLeft, 0),
                          child: KeyedSubtree(
                            key: const Key('paired-video-position'),
                            child: pip,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFloatingToast(BuildContext context, String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: Center(
        child: Container(
          key: const Key('floating-toast'),
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xE63A3A40) : const Color(0xE05E5E64),
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              height: 1.25,
            ),
          ),
        ),
      ),
    );
  }

  Color _dockForeground(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.dark
        ? theme.colorScheme.onSurface
        : Colors.black87;
  }

  Widget _buildDockShell({
    required Key key,
    required Widget circle,
    required Widget capsule,
  }) => SizedBox(
    key: key,
    height: _dockHeight,
    child: Row(
      children: [
        circle,
        const SizedBox(width: 10),
        Expanded(
          child: _FloatingDockCapsule(
            height: _dockHeight,
            padding: const EdgeInsets.all(4),
            child: capsule,
          ),
        ),
      ],
    ),
  );

  Widget _buildBottomNavStrip(
    BuildContext context, {
    ValueChanged<double>? onSwipe,
    VoidCallback? onHorizontalDragStart,
    ValueChanged<double>? onHorizontalDragUpdate,
    void Function(double distance, double velocity)? onHorizontalDragEnd,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activePillColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.07);
    final inactiveColor = _dockForeground(context);
    final myPageSelected = _tabIndex == 0;

    final dock = _buildDockShell(
      key: const Key('bottom-nav-bar'),
      circle: _buildMyPageCircleDock(
        selected: myPageSelected,
        iconColor: myPageSelected ? replicaAccentColor : inactiveColor,
      ),
      capsule: Stack(
        children: [
          if (!myPageSelected)
            Positioned.fill(
              child: Align(
                alignment: Alignment(switch (_tabIndex) {
                  3 => -1.0,
                  1 => -1 / 3,
                  4 => 1 / 3,
                  _ => 1.0,
                }, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / 4,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: activePillColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              _buildNavIconItem(
                index: 3,
                inactiveColor: inactiveColor,
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: '홈',
              ),
              _buildNavIconItem(
                index: 1,
                inactiveColor: inactiveColor,
                icon: Icons.music_note_outlined,
                selectedIcon: Icons.music_note_rounded,
                label: '음악',
              ),
              _buildNavIconItem(
                index: 4,
                inactiveColor: inactiveColor,
                icon: Icons.subscriptions_outlined,
                selectedIcon: Icons.subscriptions_rounded,
                label: '구독',
              ),
              _buildNavIconItem(
                index: 2,
                inactiveColor: inactiveColor,
                icon: Icons.search_outlined,
                selectedIcon: Icons.search_rounded,
                label: '검색',
              ),
            ],
          ),
        ],
      ),
    );
    final hasHorizontalDrag =
        onSwipe != null ||
        onHorizontalDragStart != null ||
        onHorizontalDragUpdate != null ||
        onHorizontalDragEnd != null;
    return !hasHorizontalDrag
        ? dock
        : _HorizontalSwipeArea(
            onSwipe: onSwipe,
            onDragStart: onHorizontalDragStart,
            onDragUpdate: onHorizontalDragUpdate,
            onDragEnd: onHorizontalDragEnd,
            child: dock,
          );
  }

  Widget _buildMyPageCircleDock({
    required bool selected,
    required Color iconColor,
  }) {
    final avatarUrl = _accountAvatarUrl?.trim() ?? '';
    final hasAvatar = _webSession != null && avatarUrl.startsWith('https://');
    final avatarDiameter = _dockHeight - 6;

    return Tooltip(
      message: '내 페이지',
      child: _DockCircleSurface(
        size: _dockHeight,
        accentActive: selected,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            key: const Key('dock-my-page-button'),
            customBorder: const CircleBorder(),
            onTap: () => _onDockTabPressed(0),
            child: Center(
              child: hasAvatar
                  ? ClipOval(
                      child: Image.network(
                        avatarUrl,
                        key: const Key('dock-my-page-avatar'),
                        width: avatarDiameter,
                        height: avatarDiameter,
                        cacheWidth:
                            (avatarDiameter *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round()
                                .clamp(64, 192),
                        cacheHeight:
                            (avatarDiameter *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round()
                                .clamp(64, 192),
                        filterQuality: FilterQuality.low,
                        gaplessPlayback: true,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          selected
                              ? Icons.person_rounded
                              : Icons.person_outline_rounded,
                          size: 28,
                          color: selected ? Colors.white : iconColor,
                        ),
                      ),
                    )
                  : Icon(
                      selected
                          ? Icons.person_rounded
                          : Icons.person_outline_rounded,
                      size: 28,
                      color: selected ? Colors.white : iconColor,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavIconItem({
    required int index,
    required Color inactiveColor,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
  }) {
    final selected = _tabIndex == index;
    return Expanded(
      child: _buildDockIconButton(
        icon: selected ? selectedIcon : icon,
        label: label,
        color: selected ? replicaAccentColor : inactiveColor,
        selected: selected,
        showLabel: false,
        onTap: () => _onDockTabPressed(index),
      ),
    );
  }

  Widget _buildDockIconButton({
    Key? key,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onTap,
    bool selected = false,
    bool showLabel = true,
  }) {
    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: showLabel
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 22, color: color),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.1,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              )
            : Center(child: Icon(icon, size: 24, color: color)),
      ),
    );
    if (showLabel) return button;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        selected: selected,
        button: true,
        child: button,
      ),
    );
  }

  double _tabHeaderHeight(BuildContext context) =>
      26 +
      (MediaQuery.textScalerOf(context).scale(34) * 1.15).clamp(
        42,
        double.infinity,
      );

  Widget _buildTabHeader(
    BuildContext context,
    ThemeData theme,
    String title, {
    Widget? leading,
    bool reserveBackSpace = false,
    List<Widget> actions = const [],
  }) {
    return SizedBox(
      height: _tabHeaderHeight(context),
      child: Padding(
        key: ValueKey('tab-header-$title'),
        padding: EdgeInsets.fromLTRB(
          reserveBackSpace && leading == null ? 68 : 20,
          14,
          16,
          12,
        ),
        child: Row(
          children: [
            if (leading != null) ...[leading, const SizedBox(width: 8)],
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontSize: ReplicaFontSize.pageHeader,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
            ),
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              actions[i],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMediaListRow(
    BuildContext context, {
    Key? key,
    required Color coverColor,
    required String? imageUrl,
    required String title,
    String? subtitle,
    Widget? subtitleWidget,
    bool? isDownloaded,
    bool highlighted = false,
    bool showDivider = false,
    Widget? leading,
    Widget? trailing,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.12);
    return SizedBox(
      key: key,
      height: 80,
      child: Stack(
        children: [
          Positioned.fill(
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    ?leading,
                    _CoverBox(
                      color: coverColor,
                      size: 56,
                      radius: 10,
                      imageUrl: imageUrl,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontSize: 15.5,
                              fontWeight: highlighted
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: highlighted ? replicaAccentColor : null,
                            ),
                          ),
                          if (subtitleWidget != null || subtitle != null) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (isDownloaded != null) ...[
                                  Icon(
                                    isDownloaded
                                        ? Icons.download_done_rounded
                                        : Icons.download_outlined,
                                    size: 14,
                                    color: highlighted
                                        ? replicaAccentColor
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Expanded(
                                  child:
                                      subtitleWidget ??
                                      Text(
                                        subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: highlighted
                                                  ? replicaAccentColor
                                                  : theme
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                            ),
                                      ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 4),
                      trailing,
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (showDivider)
            Positioned(
              left: leading == null ? 86 : 126,
              right: 16,
              bottom: 0,
              child: Divider(height: 0.6, thickness: 0.6, color: dividerColor),
            ),
        ],
      ),
    );
  }

  Widget _buildMyPageNavigator(BuildContext context) => Navigator(
    onDidRemovePage: (_) {},
    pages: [
      MaterialPage<void>(
        key: const ValueKey('my-page-home'),
        child: _buildSettingsWindow(context, _buildMyPage(context)),
      ),
      if (_showSettings)
        MaterialPage<void>(
          key: const ValueKey('settings-home'),
          child: _buildSettingsWindow(context, _buildSettingsPane(context)),
        ),
      if (_showWatchHistory)
        MaterialPage<void>(
          key: const ValueKey('watch-history-page'),
          child: _buildSettingsWindow(context, _buildWatchHistoryPage(context)),
        ),
      if (_selectedAccountPlaylist case final playlist?)
        MaterialPage<void>(
          key: ValueKey('account-playlist-${playlist.id}'),
          child: _buildSettingsWindow(
            context,
            _buildAccountPlaylistPage(context, playlist),
          ),
        ),
      if (_settingsSection case final section?)
        MaterialPage<void>(
          key: ValueKey('settings-${section.name}'),
          child: _buildSettingsWindow(
            context,
            _buildSettingsDetailPane(context, section),
          ),
        ),
      ..._channelStackPages(context, 0),
    ],
  );

  Widget _buildShelfHeading(
    BuildContext context,
    String title, {
    VoidCallback? onMore,
    Key? moreKey,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (onMore != null)
          TextButton(key: moreKey, onPressed: onMore, child: const Text('더보기')),
      ],
    ),
  );

  Future<void> _refreshMyPage() async {
    await Future.wait([
      _loadVideoFeed(_watchHistoryFeed, reset: true, pullToRefresh: true),
      _loadAccountPlaylists(reset: true, pullToRefresh: true),
    ]);
  }

  void _maybeLoadMoreAccountPlaylists() {
    if (!mounted ||
        _tabIndex != 0 ||
        _showSettings ||
        _showWatchHistory ||
        _selectedAccountPlaylist != null ||
        !_myPageScrollController.hasClients ||
        !_myPageScrollController.position.hasContentDimensions ||
        _myPageScrollController.position.extentAfter > 240 ||
        _accountPlaylists.loading ||
        _accountPlaylists.error != null ||
        _accountPlaylists.continuation == null) {
      return;
    }
    unawaited(_loadAccountPlaylists());
  }

  Future<void> _loadAccountPlaylists({
    bool reset = false,
    bool pullToRefresh = false,
  }) async {
    if (_webSession == null || !mounted) return;
    final feed = _accountPlaylists;
    if (!reset && (feed.loading || feed.continuation == null)) return;
    setState(() {
      if (reset) feed.reset(keepResults: pullToRefresh);
      feed.requested = true;
      feed.loading = true;
      feed.refreshing = pullToRefresh;
      feed.error = null;
    });
    final generation = feed.generation;
    try {
      final data = await widget.core.invoke({
        'op': 'account_playlists',
        'continuation': ?feed.continuation,
        'session': _webSession,
      });
      if (!mounted || feed.generation != generation) return;
      final merged = {
        if (!reset)
          for (final item in feed.items) item.id: item,
      };
      for (final raw
          in (data['playlists'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()) {
        final item = AccountPlaylist.fromJson(raw);
        if (item.id.isNotEmpty && item.url.isNotEmpty) {
          merged.putIfAbsent(item.id, () => item);
        }
      }
      setState(() {
        feed.items = merged.values.toList(growable: false);
        final next = data['continuation'] as String?;
        feed.continuation =
            next != null && next.isNotEmpty && feed.seenCursors.add(next)
            ? next
            : null;
        feed.emptyMessage = data['empty_message'] as String?;
      });
    } catch (_) {
      if (mounted && feed.generation == generation) {
        setState(() => feed.error = '재생목록을 불러오지 못했습니다.');
      }
    } finally {
      if (mounted && feed.generation == generation) {
        setState(() {
          feed.loading = false;
          feed.refreshing = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _maybeLoadMoreAccountPlaylists();
        });
      }
    }
  }

  void _openAccountPlaylist(AccountPlaylist playlist) {
    setState(() => _selectedAccountPlaylist = playlist);
    unawaited(_loadVideoFeed(_accountPlaylistVideos, reset: true));
  }

  void _closeAccountPlaylist() {
    setState(() {
      _selectedAccountPlaylist = null;
      _accountPlaylistVideos.reset();
    });
  }

  Widget _buildAccountPlaylistPage(
    BuildContext context,
    AccountPlaylist playlist, {
    _VideoFeed? feedOverride,
    VoidCallback? onBackOverride,
    Future<void> Function()? onRefreshOverride,
    VoidCallback? onRetryOverride,
  }) {
    final feed = feedOverride ?? _accountPlaylistVideos;
    final heroThumb = playlist.thumbnail.isNotEmpty
        ? playlist.thumbnail
        : (feed.results.firstOrNull?.thumbnail ?? '');
    const heroRadius = _thumbnailRadius;
    final countLabel = playlist.itemCount.isNotEmpty
        ? (playlist.itemCount.contains('동영상') ||
                  playlist.itemCount.contains('개')
              ? playlist.itemCount
              : '동영상 ${playlist.itemCount}개')
        : (feed.results.isNotEmpty ? '동영상 ${feed.results.length}개' : '');
    final metaParts = [
      '재생목록',
      if (countLabel.isNotEmpty) countLabel,
      if (playlist.subtitle.isNotEmpty) playlist.subtitle,
    ];
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: ReplicaFloatingBackOverlay(
        tooltip: '뒤로',
        onBack: onBackOverride ?? _closeAccountPlaylist,
        child: CancelableRefreshIndicator(
          edgeOffset: 56,
          onRefresh:
              onRefreshOverride ??
              () => _loadVideoFeed(
                _accountPlaylistVideos,
                reset: true,
                pullToRefresh: true,
              ),
          child: CustomScrollView(
            key: const Key('account-playlist-videos'),
            controller: feed.scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _PlaylistHeroPalette(
                  heroThumb,
                  playlist.id,
                  const Color(0xFF423A36),
                  builder: (heroPalette) => DecoratedBox(
                    key: const Key('account-playlist-hero'),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [heroPalette.mainColor, heroPalette.deepColor],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 62, 16, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(heroRadius),
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: heroThumb.isNotEmpty
                                  ? CachedCoverImage(
                                      imageUrl: heroThumb,
                                      itemId: playlist.id,
                                      highRes: true,
                                      fit: BoxFit.cover,
                                      fallback: ColoredBox(
                                        color: heroPalette.deepColor,
                                        child: const Icon(
                                          Icons.playlist_play_rounded,
                                          size: 56,
                                          color: Colors.white54,
                                        ),
                                      ),
                                    )
                                  : ColoredBox(
                                      color: heroPalette.deepColor,
                                      child: const Icon(
                                        Icons.playlist_play_rounded,
                                        size: 56,
                                        color: Colors.white54,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            playlist.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: ReplicaFontSize.displayTitle,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            metaParts.join(' • '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: ReplicaFontSize.meta,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  key: const Key('account-playlist-play-all'),
                                  onPressed: feed.results.isEmpty
                                      ? null
                                      : () => unawaited(
                                          _openAccountPlaylistVideo(
                                            playlist,
                                            feed.results,
                                            0,
                                          ),
                                        ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.22,
                                    ),
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor: Colors.white
                                        .withValues(alpha: 0.12),
                                    disabledForegroundColor: Colors.white54,
                                    minimumSize: const Size(0, 44),
                                    shape: const StadiumBorder(),
                                    side: BorderSide.none,
                                    textStyle: const TextStyle(
                                      fontSize: ReplicaFontSize.body,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 22,
                                  ),
                                  label: const Text('모두 재생'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              IconButton(
                                tooltip: 'YouTube에서 보기',
                                onPressed: () => unawaited(
                                  _videoAction(
                                    () => _adapters.openExternalUrl(
                                      'https://www.youtube.com${playlist.url}',
                                    ),
                                  ),
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.18,
                                  ),
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size.square(44),
                                ),
                                icon: const Icon(Icons.share_rounded, size: 20),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 6)),
              SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final track = feed.results[index];
                  return VideoPlaylistTrackRow(
                    key: ValueKey('video-card-${track.id}'),
                    track: track,
                    thumbnailWidth: 148,
                    radius: _thumbnailRadius.toDouble(),
                    onTap: () => unawaited(
                      _openAccountPlaylistVideo(playlist, feed.results, index),
                    ),
                    trailing: _isTrackDownloading(track.id)
                        ? _buildTrackDownloadProgressIndicator(track.id)
                        : _buildTrackContextMenuButton(
                            context,
                            track,
                            queue: feed.results,
                            fromSearch: true,
                          ),
                  );
                }, childCount: feed.results.length),
              ),
              if (!feed.refreshing && feed.loading)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: replicaAccentColor,
                      ),
                    ),
                  ),
                )
              else if (!feed.refreshing && feed.error != null)
                SliverToBoxAdapter(
                  child: Center(
                    child: TextButton(
                      onPressed:
                          onRetryOverride ??
                          () =>
                              _loadVideoFeed(feed, reset: feed.results.isEmpty),
                      child: const Text('영상을 불러오지 못했습니다. 다시 시도'),
                    ),
                  ),
                )
              else if (!feed.refreshing &&
                  feed.requested &&
                  feed.results.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      feed.emptyMessage ?? '표시할 영상이 없습니다.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(height: _dockBottomPadding(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountPlaylistCard(AccountPlaylist playlist) =>
      AccountPlaylistCard(
        key: ValueKey('account-playlist-card-${playlist.id}'),
        playlist: playlist,
        title: playlist.title,
        radius: _thumbnailRadius.toDouble(),
        onTap: () => _openAccountPlaylist(playlist),
        trailing: Builder(
          builder: (context) => IconButton(
            tooltip: '재생목록 메뉴',
            color: Theme.of(context).colorScheme.onSurface,
            icon: const Icon(Icons.more_vert),
            onPressed: () => unawaited(
              _openPlaylistCardMenu(
                context,
                playlist,
                useAccountPlaylistOp: true,
              ),
            ),
          ),
        ),
      );

  Widget _buildMyPage(BuildContext context) {
    final theme = Theme.of(context);
    final history = _watchHistoryFeed.results;
    final name = _accountName ?? (_webSession?['name'] as String?) ?? '로그인';
    final handle = _accountHandle ?? (_webSession?['handle'] as String?) ?? '';
    return Stack(
      children: [
        CancelableRefreshIndicator(
          edgeOffset: _tabHeaderHeight(context),
          onRefresh: _refreshMyPage,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            key: const Key('my-page'),
            controller: _myPageScrollController,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTabHeader(
                      context,
                      theme,
                      '내 페이지',
                      actions: [const SizedBox.square(dimension: 42)],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                      child: InkWell(
                        onTap: _webSession == null
                            ? _handleAccountAction
                            : null,
                        borderRadius: BorderRadius.circular(16),
                        child: Row(
                          children: [
                            SizedBox.square(
                              dimension: 64,
                              key: const Key('my-page-avatar'),
                              child: FittedBox(
                                child: _buildAccountAvatar(theme),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(
                                          fontSize: 26,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    handle.isEmpty
                                        ? (_webSession == null
                                              ? '계정을 연결하세요'
                                              : '')
                                        : (handle.startsWith('@')
                                              ? handle
                                              : '@$handle'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_webSession != null)
                              TextButton(
                                key: const Key('my-page-logout'),
                                onPressed: _handleAccountAction,
                                child: const Text('로그아웃'),
                              ),
                          ],
                        ),
                      ),
                    ),
                    _buildShelfHeading(
                      context,
                      '기록',
                      moreKey: const Key('my-history-more'),
                      onMore: () {
                        setState(() => _showWatchHistory = true);
                        if (!_watchHistoryFeed.requested &&
                            _webSession != null) {
                          unawaited(
                            _loadVideoFeed(_watchHistoryFeed, reset: true),
                          );
                        }
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _maybeLoadMoreVideos(_watchHistoryFeed);
                        });
                      },
                    ),
                    if (_webSession == null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        child: TextButton(
                          onPressed: _handleAccountAction,
                          child: const Text('YouTube에 로그인하면 시청 기록을 볼 수 있습니다.'),
                        ),
                      )
                    else if (_watchHistoryFeed.error != null)
                      TextButton(
                        onPressed: () =>
                            _loadVideoFeed(_watchHistoryFeed, reset: true),
                        child: const Text('시청 기록을 불러오지 못했습니다. 다시 시도'),
                      )
                    else if (_watchHistoryFeed.loading &&
                        !_watchHistoryFeed.refreshing &&
                        history.isEmpty)
                      const SizedBox(
                        height: 144,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (!_watchHistoryFeed.loading && history.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        child: Text(
                          _watchHistoryFeed.emptyMessage ?? '시청 기록이 없습니다.',
                        ),
                      )
                    else
                      SizedBox(
                        height: 144,
                        child: Builder(
                          builder: (context) {
                            final historyDecodeHeight =
                                (72 * MediaQuery.devicePixelRatioOf(context))
                                    .round()
                                    .clamp(96, 320);
                            return ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              itemCount: history.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                final track = history[index];
                                return SizedBox(
                                  width: 128,
                                  child: InkWell(
                                    onTap: () => _openVideo(track),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            _thumbnailRadius.toDouble(),
                                          ),
                                          child: AspectRatio(
                                            aspectRatio: 16 / 9,
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                CachedCoverImage(
                                                  imageUrl: track.thumbnail,
                                                  decodeHeight:
                                                      historyDecodeHeight,
                                                  fallback: ColoredBox(
                                                    color: track.coverColor,
                                                  ),
                                                  fit: BoxFit.cover,
                                                ),
                                                if (track.duration.isNotEmpty &&
                                                    !track.isLive)
                                                  Positioned(
                                                    right: 4,
                                                    bottom: 5,
                                                    child: DecoratedBox(
                                                      decoration: BoxDecoration(
                                                        color: Colors.black87,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              4,
                                                            ),
                                                      ),
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 4,
                                                              vertical: 1.5,
                                                            ),
                                                        child: Text(
                                                          track.duration,
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize:
                                                                ReplicaFontSize
                                                                    .badge,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  bottom: 0,
                                                  child: VideoWatchedProgressBar(
                                                    track: track,
                                                    barKey: ValueKey(
                                                      'history-progress-${track.id}',
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          track.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        Text(
                                          track.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 20),
                    _buildShelfHeading(context, '재생목록'),
                    if (_webSession == null)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('로그인 후 YouTube 재생목록을 확인할 수 있습니다.'),
                      ),
                  ],
                ),
              ),
              if (_webSession != null) ...[
                if (_accountPlaylists.items.isNotEmpty)
                  SliverList.builder(
                    itemCount: _accountPlaylists.items.length,
                    itemBuilder: (context, index) => _buildAccountPlaylistCard(
                      _accountPlaylists.items[index],
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_accountPlaylists.loading &&
                          !_accountPlaylists.refreshing)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      if (_accountPlaylists.error != null)
                        TextButton(
                          onPressed: () => _loadAccountPlaylists(
                            reset: _accountPlaylists.items.isEmpty,
                          ),
                          child: const Text('재생목록을 불러오지 못했습니다. 다시 시도'),
                        ),
                      if (_accountPlaylists.requested &&
                          !_accountPlaylists.loading &&
                          _accountPlaylists.error == null &&
                          _accountPlaylists.items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            _accountPlaylists.emptyMessage ?? '재생목록이 없습니다.',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: SizedBox(height: _dockBottomPadding(context)),
              ),
            ],
          ),
        ),
        Positioned(
          top: 14,
          right: 16,
          child: _DockCircleButton(
            key: const Key('my-page-settings-button'),
            tooltip: '설정',
            icon: Icons.settings_outlined,
            iconColor: replicaAccentColor,
            onPressed: () => setState(() => _showSettings = true),
          ),
        ),
      ],
    );
  }

  Widget _buildWatchHistoryPage(BuildContext context) =>
      ReplicaFloatingBackOverlay(
        tooltip: '뒤로',
        onBack: () => setState(() => _showWatchHistory = false),
        child: _webSession == null
            ? CancelableRefreshIndicator(
                edgeOffset: _tabHeaderHeight(context),
                onRefresh: () => _loadVideoFeed(
                  _watchHistoryFeed,
                  reset: true,
                  pullToRefresh: true,
                ),
                child: ListView(
                  children: [
                    _watchHistoryHeader(context),
                    TextButton(
                      onPressed: _handleAccountAction,
                      child: const Text('YouTube에 로그인하면 시청 기록을 볼 수 있습니다.'),
                    ),
                  ],
                ),
              )
            : _buildRefreshableVideoFeed(
                context,
                _watchHistoryFeed,
                bottomPadding: _dockBottomPadding(context),
                header: _watchHistoryHeader(context),
              ),
      );

  Widget _watchHistoryHeader(BuildContext context) => _buildTabHeader(
    context,
    Theme.of(context),
    '시청 기록',
    reserveBackSpace: true,
  );

  Widget _buildSettingsWindow(BuildContext context, Widget child) => Material(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: SafeArea(bottom: false, child: child),
  );

  Widget _buildSettingsPane(BuildContext context) {
    final theme = Theme.of(context);
    final categories = [
      (
        _SettingsSection.appInfo,
        '앱 정보',
        Icons.info_outline_rounded,
        'settings-app-category',
      ),
      (
        _SettingsSection.display,
        '디스플레이',
        Icons.palette_outlined,
        'settings-display-category',
      ),
      (
        _SettingsSection.quality,
        '품질',
        Icons.high_quality_outlined,
        'settings-quality-category',
      ),
      (
        _SettingsSection.storage,
        '저장소 관리',
        Icons.storage_rounded,
        'settings-storage-category',
      ),
    ];
    return ReplicaFloatingBackOverlay(
      tooltip: '뒤로',
      onBack: () => setState(() => _showSettings = false),
      child: ListView(
        key: const Key('settings-pane'),
        controller: _settingsScrollController,
        padding: EdgeInsets.only(bottom: _dockBottomPadding(context)),
        children: [
          _buildTabHeader(context, theme, '설정', reserveBackSpace: true),
          for (final (section, title, icon, key) in categories)
            _buildSettingsNavigationRow(
              theme,
              key: Key(key),
              title: title,
              icon: icon,
              onTap: () => setState(() => _settingsSection = section),
            ),
        ],
      ),
    );
  }

  Widget _buildSettingsDetailPane(
    BuildContext context,
    _SettingsSection section,
  ) {
    final theme = Theme.of(context);
    final title = switch (section) {
      _SettingsSection.appInfo => '앱 정보',
      _SettingsSection.display => '디스플레이',
      _SettingsSection.quality => '품질',
      _SettingsSection.storage => '저장소 관리',
    };
    return ReplicaFloatingBackOverlay(
      tooltip: '뒤로',
      onBack: () => setState(() => _settingsSection = null),
      child: ListView(
        key: Key('settings-${section.name}-page'),
        padding: EdgeInsets.only(bottom: _dockBottomPadding(context)),
        children: [
          _buildTabHeader(context, theme, title, reserveBackSpace: true),
          if (section == _SettingsSection.appInfo) ...[
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-update-tile'),
              title: '업데이트 확인',
              subtitle: '현재 버전 v${_env.version}',
              onTap: _isCheckingUpdate
                  ? null
                  : () => _checkForUpdates(silentIfUpToDate: false),
              trailing: _isCheckingUpdate
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
            ),
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-error-log-tile'),
              title: '오류 로그 다운로드',
              subtitle: _errorLogCount > 0
                  ? '저장된 오류 로그 $_errorLogCount건'
                  : '저장된 오류 로그 없음',
              onTap: _openErrorLogSheet,
            ),
          ],
          if (section == _SettingsSection.display) ...[
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-theme-row'),
              title: '테마',
              subtitle: _themeModeLabel(_themeMode),
              onTap: _openThemePickerDialog,
            ),
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-split-width-row'),
              title: '분할화면 탐색창 크기',
              subtitle: '${_splitWorkspaceWidth.round()}dp',
              onTap: _openSplitWidthDialog,
            ),
          ],
          if (section == _SettingsSection.quality) ...[
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-mobile-quality-row'),
              title: '모바일 네트워크 이용시 동영상 화질',
              subtitle: _videoQualityLabel(_mobileVideoQuality),
              onTap: () => _openVideoQualityPickerDialog(wifi: false),
            ),
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-wifi-quality-row'),
              title: 'Wi-Fi 이용시 동영상 화질',
              subtitle: _videoQualityLabel(_wifiVideoQuality),
              onTap: () => _openVideoQualityPickerDialog(wifi: true),
            ),
          ],
          if (section == _SettingsSection.storage) ...[
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-audio-format-row'),
              title: '다운로드 오디오 형식',
              subtitle: _audioFormatLabel(_audioFormat),
              onTap: _openAudioFormatPickerDialog,
            ),
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-unused-days-row'),
              title: '오래된 곡 자동 삭제',
              subtitle: _unusedDaysLabel(_autoDeleteUnusedDays),
              onTap: _openUnusedDaysPickerDialog,
            ),
            _buildSettingsNavigationRow(
              theme,
              key: const Key('settings-max-storage-row'),
              title: '저장 용량 제한',
              subtitle:
                  '${_maxStorageLabel(_maxStorageGb)} · 현재 ${_formatBytesLabel(_totalDownloadedBytes())}',
              onTap: _openMaxStoragePickerDialog,
            ),
          ],
        ],
      ),
    );
  }

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => '기기 테마 사용',
    ThemeMode.light => '밝은 테마',
    ThemeMode.dark => '어두운 테마',
  };

  Future<void> _openSplitWidthDialog() async {
    final controller = TextEditingController(
      text: _splitWorkspaceWidth.round().toString(),
    );
    String? errorText;
    try {
      final selected = await _showPaneWindow<double>(
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) {
            final theme = Theme.of(context);
            void submit() {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed == null ||
                  parsed < _minSplitPaneWidth.round() ||
                  parsed > _maxSplitWorkspaceWidth.round()) {
                setDialogState(() {
                  errorText =
                      '${_minSplitPaneWidth.round()}~${_maxSplitWorkspaceWidth.round()} 사이의 숫자를 입력하세요.';
                });
                return;
              }
              Navigator.of(dialogContext).pop(parsed.toDouble());
            }

            return ReplicaWindowCard(
              key: const Key('split-width-dialog'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '분할화면 탐색창 크기',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: ReplicaFontSize.sheetTitle,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '기본값 ${_defaultSplitWorkspaceWidth.round()}dp (${_minSplitPaneWidth.round()}~${_maxSplitWorkspaceWidth.round()}dp)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: ReplicaFontSize.meta,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('split-width-input'),
                      controller: controller,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => submit(),
                      onChanged: (_) {
                        if (errorText != null) {
                          setDialogState(() => errorText = null);
                        }
                      },
                      decoration: InputDecoration(
                        suffixText: 'dp',
                        errorText: errorText,
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        TextButton(
                          key: const Key('split-width-reset-button'),
                          onPressed: () {
                            controller.text = _defaultSplitWorkspaceWidth
                                .round()
                                .toString();
                            setDialogState(() => errorText = null);
                          },
                          child: const Text('기본값'),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: const Text('취소'),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          key: const Key('split-width-confirm-button'),
                          onPressed: submit,
                          child: const Text('적용'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
      if (selected == null || selected == _splitWorkspaceWidth || !mounted) {
        return;
      }
      setState(() => _splitWorkspaceWidth = selected);
      await _saveAppSettings();
    } finally {
      controller.dispose();
    }
  }

  Future<void> _openVideoQualityPickerDialog({required bool wifi}) async {
    final current = wifi ? _wifiVideoQuality : _mobileVideoQuality;
    final selected = await _showSingleChoiceDialog<String>(
      dialogKey: Key(
        wifi ? 'wifi-video-quality-dialog' : 'mobile-video-quality-dialog',
      ),
      title: wifi ? 'Wi-Fi 이용시 동영상 화질' : '모바일 네트워크 이용시 동영상 화질',
      current: current,
      options: [
        for (final option in _videoQualityOptions)
          (value: option.id, title: option.label, subtitle: null),
      ],
    );
    if (selected == null || selected == current || !mounted) return;
    setState(() {
      if (wifi) {
        _wifiVideoQuality = selected;
      } else {
        _mobileVideoQuality = selected;
      }
    });
    unawaited(
      _video?.updateNetworkQualities(
        wifiQuality: _wifiVideoQuality,
        mobileQuality: _mobileVideoQuality,
      ),
    );
    await _saveAppSettings();
  }

  String _audioFormatLabel(String format) =>
      format == 'm4a' ? 'M4A (.m4a)' : 'Opus (.opus)';

  String _unusedDaysLabel(int days) => days <= 0 ? '사용 안 함' : '$days일 이상';

  String _maxStorageLabel(int gb) => gb <= 0 ? '제한 없음' : '$gb GB';

  Widget _buildRowProgressIndicator({Key? key, double? progress}) {
    return SizedBox(
      key: key,
      width: 36,
      height: 36,
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            value: progress?.clamp(0.0, 1.0),
            strokeWidth: 2.5,
            color: replicaAccentColor,
            backgroundColor: replicaAccentColor.withValues(alpha: 0.18),
          ),
        ),
      ),
    );
  }

  Widget _buildTrackDownloadProgressIndicator(String trackId) {
    return ValueListenableBuilder<Map<String, UpdateDownloadProgress>>(
      valueListenable: _downloadManager.downloadProgress,
      builder: (_, progressMap, _) {
        final progress = progressMap[trackId];
        final ratio = progress != null ? progress.ratio : 0.0;
        return _buildRowProgressIndicator(
          key: Key('track-downloading-$trackId'),
          progress: ratio,
        );
      },
    );
  }

  Widget _buildSettingsNavigationRow(
    ThemeData theme, {
    Key? key,
    required String title,
    String? subtitle,
    IconData? icon,
    Widget? trailing,
    required VoidCallback? onTap,
  }) => ListTile(
    key: key,
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    minVerticalPadding: 12,
    leading: icon == null
        ? null
        : Icon(icon, size: 28, color: theme.colorScheme.onSurface),
    title: Text(
      title,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontSize: 16.5,
        fontWeight: FontWeight.w500,
      ),
    ),
    subtitle: subtitle == null
        ? null
        : Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 13.5,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
    trailing: trailing,
    onTap: onTap,
  );
  Future<T?> _showSingleChoiceDialog<T>({
    Key? dialogKey,
    required String title,
    String? description,
    required List<({T value, String title, String? subtitle})> options,
    required T current,
  }) {
    var selected = current;
    return _showPaneWindow<T>(
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) => ReplicaActionWindow(
          key: dialogKey,
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (description != null) ...[
                Text(description),
                const SizedBox(height: 8),
              ],
              for (final option in options)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(option.title),
                  subtitle: option.subtitle == null
                      ? null
                      : Text(option.subtitle!),
                  selected: option.value == selected,
                  trailing: option.value == selected
                      ? const Icon(
                          Icons.check_rounded,
                          color: replicaAccentColor,
                        )
                      : null,
                  onTap: () => update(() => selected = option.value),
                ),
            ],
          ),
          actions: _settingsWindowActions(
            ctx,
            () => Navigator.of(ctx).pop(selected),
          ),
        ),
      ),
    );
  }

  Future<void> _openAudioFormatPickerDialog() async {
    final chosen = await _showSingleChoiceDialog<String>(
      dialogKey: const Key('audio-format-picker-dialog'),
      title: '다운로드 오디오 형식',
      description:
          '재인코딩 없이 YouTube 원본 음원을 저장합니다. 선택한 형식이 없으면 다른 형식으로 자동 저장합니다.',
      current: _audioFormat,
      options: const [
        (value: 'opus', title: 'Opus (.opus)', subtitle: '높은 음질과 효율적인 용량 (권장)'),
        (value: 'm4a', title: 'M4A (.m4a)', subtitle: 'AAC 원본 오디오, 폭넓은 기기 호환성'),
      ],
    );
    if (chosen != null) {
      await _setAudioFormat(chosen);
    }
  }

  Future<void> _openThemePickerDialog() async {
    final chosen = await _showSingleChoiceDialog<ThemeMode>(
      dialogKey: const Key('theme-picker-dialog'),
      title: '테마',
      current: _themeMode,
      options: const [
        (
          value: ThemeMode.system,
          title: '기기 테마 사용',
          subtitle: '시스템 라이트/다크 설정을 따릅니다.',
        ),
        (value: ThemeMode.light, title: '밝은 테마', subtitle: '항상 라이트 모드로 표시합니다.'),
        (value: ThemeMode.dark, title: '어두운 테마', subtitle: '항상 다크 모드로 표시합니다.'),
      ],
    );
    if (chosen != null) {
      await _setThemeMode(chosen);
    }
  }

  Future<void> _openUnusedDaysPickerDialog() async {
    final chosen = await _showSingleChoiceDialog<int>(
      dialogKey: const Key('unused-days-picker-dialog'),
      title: '오래된 곡 자동 삭제',
      description: '일정 기간 동안 듣지 않은 저장 음원을 자동으로 삭제합니다.',
      current: _autoDeleteUnusedDays,
      options: const [
        (value: 0, title: '사용 안 함', subtitle: null),
        (value: 7, title: '7일 이상', subtitle: null),
        (value: 14, title: '14일 이상', subtitle: null),
        (value: 30, title: '30일 이상', subtitle: null),
        (value: 60, title: '60일 이상', subtitle: null),
        (value: 90, title: '90일 이상', subtitle: null),
        (value: 180, title: '180일 이상', subtitle: null),
      ],
    );
    if (chosen != null) {
      await _setAutoDeleteUnusedDays(chosen);
    }
  }

  static const List<int> _maxStorageGbChoices = [
    0,
    1,
    2,
    4,
    8,
    16,
    32,
    64,
    128,
    256,
    512,
    1024,
  ];

  Future<void> _openMaxStoragePickerDialog() async {
    final chosen = await _showSingleChoiceDialog<int>(
      dialogKey: const Key('max-storage-picker-dialog'),
      title: '저장 용량 제한',
      description: '한도를 넘으면 가장 오래 듣지 않은 곡부터 자동으로 삭제합니다.',
      current: _maxStorageGb,
      options: [
        for (final gb in _maxStorageGbChoices)
          (value: gb, title: _maxStorageLabel(gb), subtitle: null),
      ],
    );
    if (chosen != null && mounted) await _setMaxStorageGb(chosen);
  }

  Widget _buildAccountAvatar(ThemeData theme) {
    final fallback = CircleAvatar(
      radius: 20,
      backgroundColor: theme.colorScheme.surfaceContainer,
      child: Icon(
        _webSession != null ? Icons.account_circle : Icons.person_outline,
        size: 24,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final url = _accountAvatarUrl?.trim() ?? '';
    if (_webSession == null || !url.startsWith('https://')) {
      return fallback;
    }
    return ClipOval(
      child: SizedBox(
        width: 40,
        height: 40,
        child: Image.network(
          url,
          width: 40,
          height: 40,
          cacheWidth: 160,
          cacheHeight: 160,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }

  Widget _buildSearchPane(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final listBottomPadding = keyboardInset > _dockBottomPadding(context)
        ? keyboardInset + 16
        : _dockBottomPadding(context);
    final boxColor = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);
    return _buildVideoFeed(
      context,
      _searchFeed,
      bottomPadding: listBottomPadding,
      header: Column(
        children: [
          _buildTabHeader(context, theme, '검색'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: boxColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor, width: 0.8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    size: 21,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      key: const Key('search-input'),
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      cursorColor: replicaAccentColor,
                      textInputAction: TextInputAction.search,
                      onChanged: _onSearchChanged,
                      onSubmitted: _runSearch,
                      style: theme.textTheme.bodyLarge?.copyWith(fontSize: 16),
                      decoration: InputDecoration(
                        hintText: '영상, 아티스트, 노래 검색',
                        hintStyle: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 2,
                        ),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _searchController,
                    builder: (_, value, _) {
                      if (value.text.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Tooltip(
                        message: '검색어 지우기',
                        child: InkWell(
                          key: const Key('search-clear-button'),
                          customBorder: const CircleBorder(),
                          onTap: _clearSearch,
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Icon(
                              Icons.close_rounded,
                              size: 19,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          if (_showSearchSuggestions && _searchSuggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Container(
                key: const Key('search-suggestions-list'),
                decoration: BoxDecoration(
                  color: boxColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor, width: 0.8),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < _searchSuggestions.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 0.5,
                          thickness: 0.5,
                          color: borderColor,
                        ),
                      InkWell(
                        key: ValueKey('search-suggestion-$i'),
                        onTap: () =>
                            unawaited(_runSearch(_searchSuggestions[i])),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.search_rounded,
                                size: 18,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _searchSuggestions[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontSize: ReplicaFontSize.body,
                                  ),
                                ),
                              ),
                              Tooltip(
                                message: '검색창에 입력',
                                child: InkWell(
                                  key: ValueKey('search-suggestion-fill-$i'),
                                  customBorder: const CircleBorder(),
                                  onTap: () => _fillSearchSuggestion(
                                    _searchSuggestions[i],
                                  ),
                                  child: SizedBox(
                                    width: 32,
                                    height: 32,
                                    child: Icon(
                                      Icons.north_west_rounded,
                                      size: 18,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHomePane(BuildContext context) => _buildRefreshableVideoFeed(
    context,
    _homeFeed,
    refresh: true,
    bottomPadding: _dockBottomPadding(context),
    header: _buildTabHeader(context, Theme.of(context), '홈'),
  );

  Widget _buildSubscriptionsPane(BuildContext context) {
    final theme = Theme.of(context);
    if (_webSession == null) {
      return ListView(
        key: const Key('subscriptions-logged-out'),
        padding: EdgeInsets.only(bottom: _dockBottomPadding(context)),
        children: [
          _buildTabHeader(context, theme, '구독'),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: Column(
              children: [
                Icon(
                  Icons.subscriptions_outlined,
                  size: 48,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 16),
                Text(
                  'YouTube 계정으로 로그인하면 구독한 채널과 최신 영상을 볼 수 있습니다.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  key: const Key('subscriptions-login-button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: replicaAccentColor,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _handleAccountAction,
                  child: const Text('YouTube 로그인'),
                ),
              ],
            ),
          ),
        ],
      );
    }
    if (_showAllSubscriptions) {
      return ReplicaFloatingBackOverlay(
        buttonKey: const Key('all-subscriptions-back'),
        tooltip: '뒤로',
        onBack: () => setState(() => _showAllSubscriptions = false),
        child: ListView.builder(
          key: const Key('all-subscriptions-page'),
          padding: EdgeInsets.only(bottom: _dockBottomPadding(context)),
          itemCount:
              1 +
              (_subscribedChannels.isEmpty ? 1 : _subscribedChannels.length),
          itemBuilder: (context, index) {
            if (index == 0) {
              return _buildTabHeader(
                context,
                theme,
                '모든 구독 채널',
                reserveBackSpace: true,
              );
            }
            if (_subscribedChannels.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text('구독한 채널이 없습니다.', textAlign: TextAlign.center),
              );
            }
            final channel = _subscribedChannels[index - 1];
            return ListTile(
              key: ValueKey('all-subscribed-channel-${channel.id}'),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 2,
              ),
              leading: Stack(
                clipBehavior: Clip.none,
                children: [
                  VideoChannelAvatar(url: channel.avatar, size: 44),
                  if (channel.isLive)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: replicaAccentColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.scaffoldBackgroundColor,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              title: Text(
                channel.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              trailing: Builder(
                builder: (context) {
                  final subscribed = !_unsubscribedChannelIds.contains(
                    channel.id,
                  );
                  final busy = _updatingSubscriptionChannelIds.contains(
                    channel.id,
                  );
                  return FilledButton.tonal(
                    key: ValueKey('all-subscribed-toggle-${channel.id}'),
                    style: FilledButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: subscribed
                          ? theme.colorScheme.surfaceContainerHigh
                          : null,
                      foregroundColor: subscribed
                          ? theme.colorScheme.onSurface
                          : null,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(64, 34),
                    ),
                    onPressed: busy
                        ? null
                        : () => unawaited(
                            _toggleSubscriptionForChannel(channel.id),
                          ),
                    child: Text(subscribed ? '구독 취소' : '구독'),
                  );
                },
              ),
              onTap: () =>
                  _openChannelPage(channel.url, channel.title, channel.avatar),
            );
          },
        ),
      );
    }
    final selectedChannel = _selectedSubscriptionChannel;
    final activeFeed = selectedChannel != null
        ? _activeChannelFeed!
        : _subscriptionsFeed;
    final feedView = _buildRefreshableVideoFeed(
      context,
      activeFeed,
      refresh: true,
      bottomPadding: _dockBottomPadding(context),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTabHeader(
            context,
            theme,
            selectedChannel?.title ?? '구독',
            reserveBackSpace: selectedChannel != null,
          ),
          if (_subscribedChannels.isNotEmpty)
            SizedBox(
              key: const Key('subscribed-channels-strip'),
              height: 98,
              child: Row(
                children: [
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
                      itemCount: _subscribedChannels.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final channel = _subscribedChannels[index];
                        final isSelected = selectedChannel?.id == channel.id;
                        return GestureDetector(
                          key: ValueKey('subscribed-channel-${channel.id}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (isSelected) {
                              setState(
                                () => _selectedSubscriptionChannel = null,
                              );
                            } else {
                              final previous = _channelFeeds.remove(channel.id);
                              final feed =
                                  previous ??
                                  _VideoFeed(subscriptionUrl: channel.url);
                              if (previous == null) {
                                feed.scroll.addListener(
                                  () => _maybeLoadMoreVideos(feed),
                                );
                              }
                              _channelFeeds[channel.id] = feed;
                              if (_channelFeeds.length > 6) {
                                _discardChannelFeed(
                                  _channelFeeds.remove(
                                    _channelFeeds.keys.first,
                                  )!,
                                );
                              }
                              setState(
                                () => _selectedSubscriptionChannel = channel,
                              );
                              final stale =
                                  feed.loadedAt == null ||
                                  DateTime.now().difference(feed.loadedAt!) >
                                      const Duration(minutes: 5);
                              if (!feed.loading && stale) {
                                unawaited(
                                  _loadVideoFeed(
                                    feed,
                                    reset: true,
                                    pullToRefresh: feed.results.isNotEmpty,
                                  ),
                                );
                              }
                            }
                          },
                          child: SizedBox(
                            width: 68,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected
                                          ? theme.colorScheme.onSurface
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      VideoChannelAvatar(
                                        url: channel.avatar,
                                        size: 52,
                                      ),
                                      if (channel.isLive)
                                        Positioned(
                                          right: 1,
                                          bottom: 1,
                                          child: Container(
                                            width: 13,
                                            height: 13,
                                            decoration: BoxDecoration(
                                              color: replicaAccentColor,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: theme
                                                    .scaffoldBackgroundColor,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  channel.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6, bottom: 20),
                    child: TextButton(
                      key: const Key('subscriptions-all-button'),
                      onPressed: () =>
                          setState(() => _showAllSubscriptions = true),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF065FD4),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(44, 36),
                      ),
                      child: const Text(
                        '전체',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (selectedChannel != null)
            InkWell(
              key: const Key('subscriptions-view-channel'),
              onTap: () => _openChannelPage(
                selectedChannel.url,
                selectedChannel.title,
                selectedChannel.avatar,
                tabIndex: 4,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(
                  children: [
                    VideoChannelAvatar(url: selectedChannel.avatar, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selectedChannel.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '채널 보기',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Builder(
                      builder: (_) {
                        final subscribed = !_unsubscribedChannelIds.contains(
                          selectedChannel.id,
                        );
                        final busy = _updatingSubscriptionChannelIds.contains(
                          selectedChannel.id,
                        );
                        return FilledButton.tonal(
                          key: const Key(
                            'subscriptions-channel-subscribe-button',
                          ),
                          style: FilledButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: subscribed
                                ? theme.colorScheme.surfaceContainerHigh
                                : null,
                            foregroundColor: subscribed
                                ? theme.colorScheme.onSurface
                                : null,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            minimumSize: const Size(64, 34),
                          ),
                          onPressed: busy
                              ? null
                              : () => unawaited(
                                  _toggleSubscriptionForChannel(
                                    selectedChannel.id,
                                  ),
                                ),
                          child: Text(subscribed ? '구독 취소' : '구독'),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (selectedChannel == null) return feedView;
    return ReplicaFloatingBackOverlay(
      buttonKey: const Key('subscriptions-channel-back'),
      tooltip: '전체 구독으로 돌아가기',
      onBack: () => setState(() => _selectedSubscriptionChannel = null),
      child: PageStorage(
        key: ObjectKey(activeFeed),
        bucket: activeFeed.storage,
        child: KeyedSubtree(
          key: const PageStorageKey("channel-feed"),
          child: feedView,
        ),
      ),
    );
  }

  Widget _buildRefreshableVideoFeed(
    BuildContext context,
    _VideoFeed feed, {
    required double bottomPadding,
    required Widget header,
    bool refresh = false,
  }) => CancelableRefreshIndicator(
    edgeOffset: _tabHeaderHeight(context),
    onRefresh: () => _loadVideoFeed(
      feed,
      reset: true,
      refresh: refresh,
      pullToRefresh: true,
    ),
    child: _buildVideoFeed(
      context,
      feed,
      bottomPadding: bottomPadding,
      header: header,
    ),
  );

  Widget _buildVideoFeed(
    BuildContext context,
    _VideoFeed feed, {
    required double bottomPadding,
    required Widget header,
  }) {
    final home = identical(feed, _homeFeed);
    final subscriptions = identical(feed, _subscriptionsFeed);
    final history = identical(feed, _watchHistoryFeed);
    final accountPlaylist = identical(feed, _accountPlaylistVideos);
    Future<void> retry() => _loadVideoFeed(
      feed,
      reset: feed.results.isEmpty,
      refresh: (home || subscriptions) && feed.results.isEmpty,
    );
    final footer = feed.refreshing
        ? null
        : feed.loading
        ? const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(color: replicaAccentColor),
            ),
          )
        : feed.error != null
        ? TextButton(
            onPressed: retry,
            child: const Text('영상을 불러오지 못했습니다. 다시 시도'),
          )
        : feed.requested && feed.results.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              feed.emptyMessage ?? '표시할 영상이 없습니다.',
              textAlign: TextAlign.center,
            ),
          )
        : null;
    final entries = home ? feed.homeEntries : feed.results;
    return ListView.builder(
      key: Key(
        accountPlaylist
            ? 'account-playlist-videos'
            : subscriptions
            ? 'subscriptions-video-feed'
            : history
            ? 'watch-history-feed'
            : home
            ? 'home-video-feed'
            : 'search-video-feed',
      ),
      controller: feed.scroll,
      physics: home || history || accountPlaylist || subscriptions
          ? const AlwaysScrollableScrollPhysics()
          : null,
      padding: EdgeInsets.fromLTRB(0, 0, 0, bottomPadding),
      itemCount: 1 + entries.length + (footer == null ? 0 : 1),
      itemBuilder: (context, itemIndex) {
        if (itemIndex == 0) return header;
        final index = itemIndex - 1;
        if (index == entries.length) return footer!;
        final entry = entries[index];
        if (entry is ({int insertIndex, String title, List<TrackItem> items})) {
          return _buildHomeShortsShelf(context, entry);
        }
        final track = entry as TrackItem;
        final url = track.channelUrl?.trim();
        ValueNotifier<String?>? avatar;
        if (track.channelAvatar?.isNotEmpty != true &&
            url != null &&
            url.isNotEmpty) {
          avatar = _channelAvatars.putIfAbsent(
            url,
            () => ValueNotifier<String?>(null),
          );
          if (avatar.value == null) unawaited(_ensureChannelAvatar(url));
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: VideoFeedCard(
            key: ValueKey('video-card-${track.id}'),
            track: track,
            channelAvatarListenable: avatar,
            line1: track.videoLine1,
            line2: track.videoLine2,
            onTap: () => _openVideo(track),
            onChannelTap: () => unawaited(
              _openChannelForTrack(track, avatar?.value ?? track.channelAvatar),
            ),
            trailing: _isTrackDownloading(track.id)
                ? _buildTrackDownloadProgressIndicator(track.id)
                : _buildTrackContextMenuButton(
                    context,
                    track,
                    queue: feed.results,
                    fromSearch: true,
                  ),
          ),
        );
      },
    );
  }

  Widget _buildHomeShortsShelf(
    BuildContext context,
    ({int insertIndex, String title, List<TrackItem> items}) shelf,
  ) {
    final theme = Theme.of(context);
    return Padding(
      key: ValueKey('home-shorts-shelf-${shelf.insertIndex}'),
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: Row(
              children: [
                SvgPicture.asset(
                  'assets/branding/shorts.svg',
                  key: const Key('home-shorts-icon'),
                  height: 24,
                ),
                const SizedBox(width: 8),
                Text(
                  shelf.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: ReplicaFontSize.sectionTitle,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 288,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: shelf.items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final shortTrack = shelf.items[index];
                final viewsText =
                    (shortTrack.videoLine1?.trim().isNotEmpty == true
                            ? shortTrack.videoLine1!
                            : shortTrack.videoLine2 ?? '')
                        .trim();
                return SizedBox(
                  width: 162,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Material(
                      key: ValueKey('home-short-card-${shortTrack.id}'),
                      color: Colors.black,
                      child: InkWell(
                        onTap: () => _openVideo(shortTrack),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (shortTrack.thumbnail.isNotEmpty)
                              VideoNetworkImage(
                                shortTrack.thumbnail,
                                width: 162,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    ColoredBox(color: shortTrack.coverColor),
                              )
                            else
                              ColoredBox(color: shortTrack.coverColor),
                            const Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: 44,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x88000000),
                                      Color(0x00000000),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              height: 104,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      Color(0xCC000000),
                                      Color(0x00000000),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 2,
                              right: 2,
                              child: Builder(
                                builder: (anchorContext) => Tooltip(
                                  message: '더보기',
                                  child: InkWell(
                                    key: ValueKey(
                                      'home-short-more-${shortTrack.id}',
                                    ),
                                    customBorder: const CircleBorder(),
                                    onTap: () => unawaited(
                                      _openTrackContextMenu(
                                        anchorContext,
                                        shortTrack,
                                        queue: shelf.items,
                                        fromSearch: true,
                                      ),
                                    ),
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.more_horiz_rounded,
                                        size: 18,
                                        color: Colors.white,
                                        shadows: [
                                          Shadow(
                                            color: Color(0x80000000),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 10,
                              right: 10,
                              bottom: 10,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    shortTrack.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: ReplicaFontSize.body,
                                      fontWeight: FontWeight.w700,
                                      height: 1.25,
                                      shadows: [
                                        Shadow(
                                          color: Color(0x99000000),
                                          blurRadius: 4,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (viewsText.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      viewsText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: ReplicaFontSize.meta,
                                        fontWeight: FontWeight.w500,
                                        shadows: [
                                          Shadow(
                                            color: Color(0x99000000),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openPlaylistDetail(PlaylistItem playlist) {
    final isAllSongs = playlist.id == _allSongsPlaylistId;
    setState(() {
      _isEditingPlaylist = false;
      _editingTracks = const [];
      _selectedEditingTracks.clear();
      _selectedPlaylistId = playlist.id;
    });
    if (!isAllSongs && playlist.isRemote) {
      _loadPlaylistTracks(playlist);
    }
  }

  String? _playlistCoverUrl(PlaylistItem playlist) {
    if (playlist.tracks.isNotEmpty &&
        playlist.tracks.first.thumbnail.isNotEmpty) {
      return playlist.tracks.first.thumbnail;
    }
    return playlist.thumbnail.isNotEmpty ? playlist.thumbnail : null;
  }

  Widget _buildLibraryNavigator(
    BuildContext context,
    List<PlaylistItem> playlists,
  ) {
    final musicPlaylists = [_historyPlaylist, _allSongsPlaylist, ...playlists];
    final detail = _selectedPlaylist;

    return Navigator(
      key: const ValueKey('tab-library-nav'),
      onDidRemovePage: (_) {},
      pages: [
        MaterialPage<void>(
          key: const ValueKey('library-home'),
          child: SafeArea(
            bottom: false,
            child: _buildLibraryPane(context, musicPlaylists),
          ),
        ),
        if (_showAllPlaylists)
          MaterialPage<void>(
            key: const ValueKey('library-all-playlists'),
            child: _buildCollectionPage(context, musicPlaylists),
          ),
        if (detail != null)
          MaterialPage<void>(
            key: const ValueKey('playlist-detail'),
            child: Material(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: _buildPlaylistDetailPane(context, detail),
            ),
          ),
        if (_selectedMusicPlaylist case final playlist?)
          MaterialPage<void>(
            key: ValueKey('music-discovery-playlist-${playlist.id}'),
            child: _buildSettingsWindow(
              context,
              _buildMusicPlaylistPage(context, playlist),
            ),
          ),
        ..._channelStackPages(context, 1),
      ],
    );
  }

  Key _libraryPlaylistKey(PlaylistItem playlist) {
    if (playlist.id == _allSongsPlaylistId) {
      return const Key('playlist-tile-all-songs');
    }
    if (_isHistoryPlaylist(playlist)) {
      return const Key('playlist-tile-history');
    }
    return Key('playlist-tile-${playlist.id}');
  }

  Widget? _buildPlaylistStatus(PlaylistItem playlist) {
    final progress = _playlistDownloadProgress[playlist.id];
    if (progress != null) {
      return _buildRowProgressIndicator(
        key: Key('playlist-downloading-${playlist.id}'),
        progress: progress.total > 0 ? progress.done / progress.total : null,
      );
    }
    if (_isPlaylistSyncing(playlist.id)) {
      return _buildRowProgressIndicator(
        key: Key('playlist-syncing-${playlist.id}'),
      );
    }
    return null;
  }

  Widget _buildCollectionPage(
    BuildContext context,
    List<PlaylistItem> playlists,
  ) {
    final theme = Theme.of(context);
    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        bottom: false,
        child: ReplicaFloatingBackOverlay(
          tooltip: '뒤로',
          onBack: () => setState(() => _showAllPlaylists = false),
          child: ListView.builder(
            key: const Key('all-playlists-page'),
            padding: EdgeInsets.only(bottom: _dockBottomPadding(context)),
            itemCount: playlists.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return _buildTabHeader(
                  context,
                  theme,
                  '재생목록',
                  reserveBackSpace: true,
                );
              }
              final playlist = playlists[index - 1];
              return _buildMediaListRow(
                context,
                key: Key('all-playlists-item-${playlist.id}'),
                coverColor: playlist.coverColor,
                imageUrl: _playlistCoverUrl(playlist),
                title: _displayTitleForPlaylist(playlist),
                showDivider: index - 1 < playlists.length - 1,
                trailing:
                    _buildPlaylistStatus(playlist) ??
                    _buildPlaylistRowContextMenuButton(context, playlist),
                onTap: () => _openPlaylistDetail(playlist),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPlaylistShelf(
    BuildContext context,
    List<PlaylistItem> playlists,
  ) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildShelfHeading(
          context,
          '재생목록',
          onMore: () => setState(() => _showAllPlaylists = true),
          moreKey: const Key('playlists-shelf-more-button'),
        ),
        SizedBox(
          height: 168,
          child: ListView.separated(
            key: const PageStorageKey('playlists-shelf-list'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: playlists.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final playlist = playlists[index];
              final status = _buildPlaylistStatus(playlist);
              return SizedBox(
                width: 128,
                child: InkWell(
                  key: _libraryPlaylistKey(playlist),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _openPlaylistDetail(playlist),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          _CoverBox(
                            color: playlist.coverColor,
                            size: 128,
                            radius: 10,
                            imageUrl: _playlistCoverUrl(playlist),
                          ),
                          if (status != null)
                            Positioned(top: 4, right: 4, child: status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        height: 36,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _displayTitleForPlaylist(playlist),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            _buildPlaylistRowContextMenuButton(
                              context,
                              playlist,
                              onCard: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _loadPopularMusic({
    bool refresh = false,
    bool pullToRefresh = false,
  }) async {
    if (!mounted) return;
    if (_popularMusicLoading && !refresh) return;
    final generation = ++_popularMusicGeneration;
    setState(() {
      _popularMusicLoading = true;
      _popularMusicRefreshing = pullToRefresh;
      _popularMusicError = null;
      _popularMusicNotice = null;
    });
    try {
      final country = _selectedMusicCountry;
      final data = await widget.core.invoke({
        'op': 'popular_music',
        'country': ?country,
        if (refresh) 'refresh': true,
        if (_webSession != null) 'session': _webSession,
      });
      if (!mounted || generation != _popularMusicGeneration) return;
      final sections = (data['sections'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MusicFeedSection.fromJson)
          .where((section) => section.entries.isNotEmpty)
          .toList(growable: false);
      final notice = data['partial_error'] != null
          ? '최신 추천 음악을 불러오지 못해 저장된 목록을 표시합니다.'
          : sections.isEmpty
          ? (data['empty_message'] as String? ?? '표시할 추천 음악이 없습니다.')
          : null;
      final cacheKey = country ?? '';
      _popularMusicByCountry.remove(cacheKey);
      _popularMusicByCountry[cacheKey] = (sections: sections, notice: notice);
      while (_popularMusicByCountry.length > _maxCachedMusicCountries) {
        _popularMusicByCountry.remove(_popularMusicByCountry.keys.first);
      }
      setState(() {
        _popularMusic = sections;
        _popularMusicNotice = notice;
      });
    } catch (_) {
      if (mounted && generation == _popularMusicGeneration) {
        setState(() => _popularMusicError = '추천 음악을 불러오지 못했습니다.');
      }
    } finally {
      if (mounted && generation == _popularMusicGeneration) {
        setState(() {
          _popularMusicLoading = false;
          _popularMusicRefreshing = false;
        });
      }
    }
  }

  void _closeMusicPlaylist() {
    setState(() {
      _selectedMusicPlaylist = null;
      _musicPlaylistFeed.reset();
    });
  }

  void _maybeLoadMoreMusicPlaylist() {
    final feed = _musicPlaylistFeed;
    if (_tabIndex != 1 ||
        _selectedMusicPlaylist == null ||
        !feed.scroll.hasClients ||
        !feed.scroll.position.hasContentDimensions ||
        feed.scroll.position.extentAfter > 240 ||
        feed.loading ||
        feed.error != null ||
        feed.continuation == null) {
      return;
    }
    unawaited(_loadMusicPlaylist());
  }

  Future<void> _loadMusicPlaylist({
    bool reset = false,
    bool pullToRefresh = false,
  }) async {
    final playlist = _selectedMusicPlaylist;
    final feed = _musicPlaylistFeed;
    if (playlist == null || !mounted) return;
    if (!reset && (feed.loading || feed.continuation == null)) return;
    setState(() {
      if (reset) feed.reset(keepResults: pullToRefresh);
      feed.requested = true;
      feed.loading = true;
      feed.refreshing = pullToRefresh;
      feed.error = null;
    });
    final generation = feed.generation;
    try {
      final data = await widget.core.invoke({
        'op': 'music_playlist_tracks',
        'url': playlist.url,
        'continuation': ?feed.continuation,
        if (_webSession != null) 'session': _webSession,
      });
      if (!mounted || generation != feed.generation) return;
      final merged = {
        if (!reset)
          for (final track in feed.results) track.id: track,
      };
      for (final raw
          in (data['tracks'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()) {
        final track = TrackItem.fromCoreJson(raw);
        if (track.id.isNotEmpty) merged.putIfAbsent(track.id, () => track);
      }
      setState(() {
        feed.results = merged.values.toList(growable: false);
        final next = data['continuation'] as String?;
        feed.continuation =
            next != null && next.isNotEmpty && feed.seenCursors.add(next)
            ? next
            : null;
        feed.emptyMessage = data['empty_message'] as String?;
      });
    } catch (_) {
      if (mounted && generation == feed.generation) {
        setState(() => feed.error = '음악을 불러오지 못했습니다.');
      }
    } finally {
      if (mounted && generation == feed.generation) {
        setState(() {
          feed.loading = false;
          feed.refreshing = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _maybeLoadMoreMusicPlaylist();
        });
      }
    }
  }

  String _musicRegionLabel(String code) {
    for (final region in _availableMusicRegions) {
      if (region.code == code) return region.label;
    }
    return code;
  }

  Future<void> _ensureMusicRegionsLoaded() async {
    if (_musicRegionsLoaded) return;
    try {
      final data = await widget.core.invoke({'op': 'music_regions'});
      final parsed = (data['regions'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (r) => (
              code: ((r['code'] as String?) ?? '').trim().toUpperCase(),
              label: ((r['label'] as String?) ?? '').trim(),
            ),
          )
          .where((r) => r.code.length == 2 && r.label.isNotEmpty)
          .toList(growable: false);
      if (mounted && parsed.isNotEmpty) {
        setState(() {
          _availableMusicRegions = parsed;
          _musicRegionsLoaded = true;
        });
      }
    } catch (_) {}
  }

  void _selectMusicCountry(String? countryCode) {
    if (_selectedMusicCountry == countryCode) return;
    final cached = _popularMusicByCountry[countryCode ?? ''];
    if (cached != null) {
      ++_popularMusicGeneration;
      setState(() {
        _selectedMusicCountry = countryCode;
        _popularMusic = cached.sections;
        _popularMusicNotice = cached.notice;
        _popularMusicError = null;
        _popularMusicLoading = false;
        _popularMusicRefreshing = false;
      });
      return;
    }
    setState(() {
      _selectedMusicCountry = countryCode;
      _popularMusic = const [];
      _popularMusicError = null;
      _popularMusicNotice = null;
    });
    unawaited(_loadPopularMusic(refresh: true));
  }

  Future<void> _showFavoriteMusicCountriesDialog() async {
    unawaited(_ensureMusicRegionsLoaded());
    final draft = List<String>.of(_favoriteMusicCountries);
    var query = '';
    final saved = await _showPaneWindow<List<String>>(
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final theme = Theme.of(context);
          final lower = query.trim().toLowerCase();
          final regionByCode = {
            for (final r in _availableMusicRegions) r.code: r,
          };
          final favoriteItems =
              [
                    for (final code in draft)
                      regionByCode[code] ?? (code: code, label: code),
                  ]
                  .where(
                    (r) =>
                        lower.isEmpty ||
                        r.label.toLowerCase().contains(lower) ||
                        r.code.toLowerCase().contains(lower),
                  )
                  .toList(growable: false);
          final favoriteSet = draft.toSet();
          final otherItems = _availableMusicRegions
              .where(
                (r) =>
                    !favoriteSet.contains(r.code) &&
                    (lower.isEmpty ||
                        r.label.toLowerCase().contains(lower) ||
                        r.code.toLowerCase().contains(lower)),
              )
              .toList(growable: false);
          return ReplicaActionWindow(
            title: const Text('즐겨찾기 국가 설정'),
            scrollable: false,
            content: SizedBox(
              height: 360,
              child: Column(
                children: [
                  TextField(
                    key: const Key('music-region-search-input'),
                    decoration: const InputDecoration(
                      hintText: '국가 검색',
                      prefixIcon: Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                    ),
                    onChanged: (value) => setDialogState(() => query = value),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: [
                        if (favoriteItems.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
                            child: Text(
                              '즐겨찾기한 국가',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          for (final region in favoriteItems)
                            ListTile(
                              key: ValueKey('music-region-opt-${region.code}'),
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              title: Text(region.label),
                              subtitle: Text(region.code),
                              trailing: const Icon(
                                Icons.star_rounded,
                                color: replicaAccentColor,
                              ),
                              onTap: () => setDialogState(() {
                                draft.remove(region.code);
                              }),
                            ),
                          const Divider(height: 16),
                        ],
                        for (final region in otherItems)
                          ListTile(
                            key: ValueKey('music-region-opt-${region.code}'),
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            title: Text(region.label),
                            subtitle: Text(region.code),
                            trailing: Icon(
                              Icons.star_outline_rounded,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            onTap: () => setDialogState(() {
                              if (!draft.contains(region.code)) {
                                draft.add(region.code);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              ReplicaWindowAction(
                label: '취소',
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
              ReplicaWindowAction(
                label: '저장',
                onPressed: () => Navigator.of(dialogContext).pop(draft),
              ),
            ],
          );
        },
      ),
    );
    if (saved == null || !mounted) return;
    final selectedRemoved =
        _selectedMusicCountry != null && !saved.contains(_selectedMusicCountry);
    setState(() {
      _favoriteMusicCountries = List<String>.unmodifiable(saved);
      if (selectedRemoved) {
        _selectedMusicCountry = null;
        _popularMusic = const [];
      }
    });
    await _saveAppSettings();
    if (selectedRemoved) {
      unawaited(_loadPopularMusic(refresh: true));
    }
  }

  Widget _buildMusicRegionBar(BuildContext context) {
    final theme = Theme.of(context);
    Widget chip({
      required Key key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) => ChoiceChip(
      key: key,
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: replicaAccentColor,
      labelStyle: TextStyle(
        color: selected ? Colors.white : theme.colorScheme.onSurface,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: ReplicaFontSize.meta,
      ),
      side: BorderSide.none,
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
      shape: const StadiumBorder(),
      onSelected: (_) => onTap(),
    );

    return SizedBox(
      height: 52,
      child: ListView(
        key: const Key('music-region-bar'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
        children: [
          chip(
            key: const Key('music-region-chip-local'),
            label: '현재 위치',
            selected: _selectedMusicCountry == null,
            onTap: () => _selectMusicCountry(null),
          ),
          for (final code in _favoriteMusicCountries) ...[
            const SizedBox(width: 8),
            chip(
              key: ValueKey('music-region-chip-$code'),
              label: _musicRegionLabel(code),
              selected: _selectedMusicCountry == code,
              onTap: () => _selectMusicCountry(code),
            ),
          ],
          const SizedBox(width: 8),
          IconButton(
            key: const Key('music-region-favorites-button'),
            tooltip: '국가 즐겨찾기 설정',
            onPressed: () => unawaited(_showFavoriteMusicCountriesDialog()),
            style: IconButton.styleFrom(
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              minimumSize: const Size.square(36),
            ),
            icon: Icon(
              _favoriteMusicCountries.isNotEmpty
                  ? Icons.star_rounded
                  : Icons.star_outline_rounded,
              size: 20,
              color: _favoriteMusicCountries.isNotEmpty
                  ? replicaAccentColor
                  : theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  AccountPlaylist _toAccountPlaylist(MusicFeedPlaylist playlist) =>
      AccountPlaylist(
        id: playlist.id,
        title: playlist.title,
        url: playlist.url,
        subtitle: playlist.subtitle,
        thumbnail: playlist.thumbnail,
        itemCount: playlist.itemCount,
      );

  Widget _buildPopularMusicSection(
    BuildContext context,
    MusicFeedSection section,
    int index,
  ) => MusicDiscoveryShelf(
    key: ValueKey('popular-music-section-$index'),
    section: section,
    onPlaylist: (playlist) =>
        _openTabPlaylist(_toAccountPlaylist(playlist), tabIndex: 1),
    onPlaylistMenu: (anchorContext, playlist) => unawaited(
      _openPlaylistCardMenu(anchorContext, _toAccountPlaylist(playlist)),
    ),
    onSong: (track) => unawaited(_openVideo(track)),
  );

  Widget _buildMusicPlaylistPage(
    BuildContext context,
    MusicFeedPlaylist playlist,
  ) {
    final feed = _musicPlaylistFeed;
    return ReplicaFloatingBackOverlay(
      tooltip: '뒤로',
      onBack: _closeMusicPlaylist,
      child: CancelableRefreshIndicator(
        edgeOffset: _tabHeaderHeight(context),
        onRefresh: () => _loadMusicPlaylist(reset: true, pullToRefresh: true),
        child: ListView.builder(
          key: const Key('popular-music-playlist-tracks'),
          controller: feed.scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: _dockBottomPadding(context)),
          itemCount: feed.results.length + 2,
          itemBuilder: (context, index) {
            if (index == 0) {
              return _buildTabHeader(
                context,
                Theme.of(context),
                playlist.title,
                reserveBackSpace: true,
              );
            }
            if (index == feed.results.length + 1) {
              if (feed.refreshing) {
                return const SizedBox.shrink();
              }
              if (feed.loading) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (feed.error != null) {
                return TextButton(
                  onPressed: () =>
                      _loadMusicPlaylist(reset: feed.results.isEmpty),
                  child: const Text('음악을 불러오지 못했습니다. 다시 시도'),
                );
              }
              if (feed.results.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(feed.emptyMessage ?? '표시할 음악이 없습니다.'),
                );
              }
              return const SizedBox.shrink();
            }
            final track = feed.results[index - 1];
            return _buildMediaListRow(
              context,
              key: Key('popular-music-track-${track.id}'),
              coverColor: track.coverColor,
              imageUrl: track.thumbnail,
              title: track.title,
              subtitle: '${track.artist} • ${track.duration}',
              isDownloaded: _downloadManager.library[track.id] != null,
              highlighted: _activeTrack?.id == track.id,
              trailing: _isTrackDownloading(track.id)
                  ? _buildTrackDownloadProgressIndicator(track.id)
                  : _buildTrackContextMenuButton(
                      context,
                      track,
                      queue: feed.results,
                    ),
              onTap: () => _onTrackRowTap(track, queue: feed.results),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLibraryPane(
    BuildContext context,
    List<PlaylistItem> musicPlaylists,
  ) {
    final theme = Theme.of(context);
    final showLoading =
        _popularMusicLoading &&
        !_popularMusicRefreshing &&
        _popularMusic.isEmpty;
    final hasError = _popularMusicError != null;
    final hasNotice = _popularMusicNotice != null;
    final prefixItems = <Widget>[
      _buildTabHeader(
        context,
        theme,
        '음악',
        actions: [const SizedBox(width: 42, height: 42)],
      ),
      _buildPlaylistShelf(context, musicPlaylists),
      _buildShelfHeading(context, '추천 음악'),
      _buildMusicRegionBar(context),
      if (showLoading)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      if (hasError)
        TextButton(
          key: const Key('popular-music-retry'),
          onPressed: () => _loadPopularMusic(refresh: true),
          child: const Text('추천 음악을 불러오지 못했습니다. 다시 시도'),
        ),
      if (hasNotice)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Text(_popularMusicNotice!),
        ),
    ];
    return Stack(
      children: [
        CancelableRefreshIndicator(
          edgeOffset: _tabHeaderHeight(context),
          indicatorKey: const Key('library-refresh-indicator'),
          color: replicaAccentColor,
          onRefresh: _refreshLibrary,
          child: ListView.builder(
            key: const Key('library-music-feed'),
            physics: const AlwaysScrollableScrollPhysics(),
            controller: _libraryScrollController,
            cacheExtent: 600,
            padding: EdgeInsets.only(bottom: _dockBottomPadding(context)),
            itemCount: prefixItems.length + _popularMusic.length,
            itemBuilder: (context, index) {
              if (index < prefixItems.length) {
                return prefixItems[index];
              }
              final sectionIndex = index - prefixItems.length;
              return RepaintBoundary(
                child: _buildPopularMusicSection(
                  context,
                  _popularMusic[sectionIndex],
                  sectionIndex,
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 14,
          right: 16,
          child: _DockCircleButton(
            key: const Key('create-playlist-button'),
            tooltip: '새 음악 재생목록',
            icon: Icons.add,
            iconColor: replicaAccentColor,
            size: 42,
            iconSize: 24,
            onPressed: () => _showCreatePlaylistDialog(context),
          ),
        ),
      ],
    );
  }

  Widget _buildPlaylistEditTracks({required bool canReorder}) {
    Widget buildTrack(BuildContext context, int index) {
      final track = _editingTracks[index];
      final selected = _selectedEditingTracks.contains(track);

      return _buildMediaListRow(
        context,
        key: ObjectKey(track),
        coverColor: track.coverColor,
        imageUrl: track.thumbnail,
        title: track.title,
        subtitle: '${track.artist} • ${track.duration}',
        isDownloaded: _downloadManager.library[track.id] != null,
        highlighted: _activeTrack?.id == track.id,
        showDivider: index < _editingTracks.length - 1,
        leading: Semantics(
          checked: selected,
          child: Padding(
            key: Key('edit-select-${track.id}'),
            padding: const EdgeInsets.only(right: 16),
            child: _playlistSelectionIcon(context, selected),
          ),
        ),
        trailing: canReorder
            ? ReorderableDragStartListener(
                index: index,
                enabled: !_isSavingPlaylistEdit,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(
                    Icons.drag_handle_rounded,
                    key: Key('edit-drag-${track.id}'),
                  ),
                ),
              )
            : null,
        onTap: () {
          if (_isSavingPlaylistEdit) return;
          setState(() {
            if (!_selectedEditingTracks.remove(track)) {
              _selectedEditingTracks.add(track);
            }
          });
        },
      );
    }

    if (!canReorder) {
      return SliverFixedExtentList.builder(
        itemExtent: 80,
        itemCount: _editingTracks.length,
        itemBuilder: buildTrack,
      );
    }
    return SliverReorderableList(
      itemCount: _editingTracks.length,
      itemBuilder: buildTrack,
      onReorder: (from, to) {
        setState(() {
          final track = _editingTracks.removeAt(from);
          _editingTracks.insert(from < to ? to - 1 : to, track);
        });
      },
    );
  }

  Widget _slideDock(Widget child) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 210),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.bottomCenter,
        children: [
          for (final widget in previous) IgnorePointer(child: widget),
          ?current,
        ],
      ),
      transitionBuilder: (child, animation) => SlideTransition(
        position: animation.drive(
          Tween(begin: const Offset(0, 1.5), end: Offset.zero),
        ),
        child: child,
      ),
      child: child,
    );
  }

  bool get _allEditingTracksSelected =>
      _editingTracks.isNotEmpty &&
      _selectedEditingTracks.length == _editingTracks.length;

  void _toggleAllEditingTracks() {
    final allSelected = _allEditingTracksSelected;
    setState(() {
      _selectedEditingTracks.clear();
      if (!allSelected) _selectedEditingTracks.addAll(_editingTracks);
    });
  }

  Widget _playlistSelectionIcon(BuildContext context, bool selected) {
    return Icon(
      selected
          ? Icons.check_circle_rounded
          : Icons.radio_button_unchecked_rounded,
      color: selected
          ? replicaAccentColor
          : Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }

  Future<void> _openAddTracksToPlaylistDialog(List<TrackItem> tracks) async {
    if (tracks.isEmpty) {
      return;
    }
    final gen = _sessionGeneration;
    List<PlaylistItem> readEligiblePlaylists() => _visiblePlaylists;

    var playlists = readEligiblePlaylists();
    final selectedIds = <String>{};

    final confirmed = await _showPaneWindow<bool>(
      fromNowPlaying: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final theme = Theme.of(context);
            return ReplicaWindowCard(
              key: const Key('add-tracks-to-playlist-dialog'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: CustomScrollView(
                      shrinkWrap: true,
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 10, 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '음악 재생목록에 추가 (${tracks.length}곡)',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontSize: ReplicaFontSize.sheetTitle,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: '닫기',
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(false),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (playlists.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 28,
                              ),
                              child: Center(
                                child: Text(
                                  '저장할 음악 재생목록이 없습니다.\n아래에서 새 음악 재생목록을 만들어 주세요.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            sliver: SliverList.builder(
                              itemCount: playlists.length,
                              itemBuilder: (_, index) {
                                final pl = playlists[index];
                                final checked = selectedIds.contains(pl.id);
                                return InkWell(
                                  key: Key('playlist-check-row-${pl.id}'),
                                  onTap: () {
                                    setDialogState(() {
                                      if (!selectedIds.remove(pl.id)) {
                                        selectedIds.add(pl.id);
                                      }
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        _playlistSelectionIcon(
                                          context,
                                          checked,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            _displayTitleForPlaylist(pl),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.bodyLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                            child: Material(
                              color: theme.colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () async {
                                  final beforeIds = playlists
                                      .map((p) => p.id)
                                      .toSet();
                                  await _showCreatePlaylistDialog(context);
                                  if (!context.mounted) return;
                                  final refreshed = readEligiblePlaylists();
                                  final newlyCreated = refreshed
                                      .where((p) => !beforeIds.contains(p.id))
                                      .toList();
                                  setDialogState(() {
                                    playlists = refreshed;
                                    for (final created in newlyCreated) {
                                      selectedIds.add(created.id);
                                    }
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.add_rounded,
                                        size: 20,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '새 음악 재생목록',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ReplicaWindowActionBar(
                    actions: [
                      ReplicaWindowAction(
                        label: '취소',
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                      ),
                      ReplicaWindowAction(
                        key: const Key('save-dialog-confirm'),
                        label: '추가',
                        foregroundColor: replicaAccentColor,
                        onPressed: selectedIds.isEmpty
                            ? null
                            : () => Navigator.of(dialogContext).pop(true),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirmed != true ||
        selectedIds.isEmpty ||
        !mounted ||
        gen != _sessionGeneration) {
      return;
    }

    final byId = {for (final pl in readEligiblePlaylists()) pl.id: pl};
    final addedPerPlaylist = <String, List<TrackItem>>{};
    final versionUpdates = <String, ({int ts, String title})>{};

    for (final pid in selectedIds) {
      final pl = byId[pid];
      if (pl == null) continue;
      final existingIds = pl.tracks.map((t) => t.id).toSet();
      final toAdd = tracks
          .where((t) => existingIds.add(t.id))
          .toList(growable: false);
      if (toAdd.isEmpty) continue;
      addedPerPlaylist[pid] = toAdd;
      final newTs = nextPlaylistTimestamp(pl.updatedAt);
      versionUpdates[pid] = (
        ts: newTs,
        title: buildVersionedRemoteTitle(pl.remoteTitle, newTs),
      );
    }

    if (addedPerPlaylist.isEmpty) {
      _showSnack('선택한 곡이 이미 음악 재생목록에 있습니다.');
      return;
    }

    setState(() {
      _rawPlaylists = _rawPlaylists
          .map((item) {
            final toAdd = addedPerPlaylist[item.id];
            if (toAdd == null) return item;
            final bumped = versionUpdates[item.id];
            return item.copyWith(
              remoteTitle: bumped?.title ?? item.remoteTitle,
              updatedAt: bumped?.ts ?? item.updatedAt,
              tracks: [...item.tracks, ...toAdd],
              thumbnail: item.thumbnail.isNotEmpty
                  ? item.thumbnail
                  : toAdd.first.thumbnail,
            );
          })
          .toList(growable: false);
    });
    await _saveCachedPlaylists();
    if (mounted) {
      _showSnack('음악 재생목록 ${addedPerPlaylist.length}곳에 추가했습니다.');
    }

    for (final entry in addedPerPlaylist.entries) {
      final pl = byId[entry.key];
      if (pl == null || !pl.isRemote || _webSession == null) continue;
      final bumped = versionUpdates[entry.key];
      unawaited(() async {
        _beginPlaylistSync(pl.id);
        try {
          for (var i = 0; i < entry.value.length; i++) {
            final track = entry.value[i];
            final isLast = i == entry.value.length - 1;
            await widget.core.invoke({
              'op': 'add_to_playlist',
              'playlist_id': pl.id,
              'video_id': track.id,
              if (isLast && bumped != null) 'new_remote_title': bumped.title,
              'session': _webSession,
            });
          }
        } catch (_) {
          if (mounted && gen == _sessionGeneration) {
            setState(() {
              _rawPlaylists = _rawPlaylists
                  .map(
                    (item) => item.id == pl.id
                        ? item.copyWith(hasPendingLocalEdit: true)
                        : item,
                  )
                  .toList(growable: false);
            });
            unawaited(_saveCachedPlaylists());
          }
        } finally {
          _endPlaylistSync(pl.id);
        }
      }());
    }
  }

  Widget _buildPlaylistEditDock(BuildContext context) {
    final hasSelection =
        _selectedEditingTracks.isNotEmpty && !_isSavingPlaylistEdit;
    final canSelectAll = _editingTracks.isNotEmpty && !_isSavingPlaylistEdit;
    final allSelected = _allEditingTracksSelected;
    final theme = Theme.of(context);
    final activeColor = _dockForeground(context);
    final disabledColor = theme.colorScheme.onSurfaceVariant.withValues(
      alpha: 0.4,
    );
    final actionColor = hasSelection ? activeColor : disabledColor;

    return _buildDockShell(
      key: const Key('playlist-edit-dock'),
      circle: Semantics(
        container: true,
        label: '전체 선택',
        checked: allSelected,
        child: _DockCircleSurface(
          size: _dockHeight,
          accentActive: allSelected,
          child: SizedBox.expand(
            child: _buildDockIconButton(
              key: const Key('detail-edit-select-all'),
              icon: allSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              label: '전체',
              color: allSelected
                  ? Colors.white
                  : (canSelectAll ? activeColor : disabledColor),
              selected: allSelected,
              onTap: canSelectAll ? _toggleAllEditingTracks : null,
            ),
          ),
        ),
      ),
      capsule: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: '음악 재생목록에 추가',
              child: _buildDockIconButton(
                key: const Key('playlist-edit-add-to-playlist'),
                icon: Icons.playlist_add_rounded,
                label: '추가',
                color: actionColor,
                onTap: hasSelection
                    ? () {
                        final selected = _editingTracks
                            .where(_selectedEditingTracks.contains)
                            .toList(growable: false);
                        unawaited(_openAddTracksToPlaylistDialog(selected));
                      }
                    : null,
              ),
            ),
          ),
          Expanded(
            child: _buildDockIconButton(
              key: const Key('playlist-edit-delete'),
              icon: Icons.delete_outline_rounded,
              label: '삭제',
              color: actionColor,
              onTap: hasSelection
                  ? () {
                      setState(() {
                        _editingTracks.removeWhere(
                          _selectedEditingTracks.contains,
                        );
                        _selectedEditingTracks.clear();
                      });
                    }
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaylistDetailPane(BuildContext context, PlaylistItem playlist) {
    final isAllSongs = playlist.id == _allSongsPlaylistId;
    final topInset = MediaQuery.paddingOf(context).top;
    final fallbackWidth = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final displayTitle = _displayTitleForPlaylist(playlist);
    final heroTrack = playlist.tracks.isNotEmpty ? playlist.tracks.first : null;
    final heroImageUrl = (heroTrack != null && heroTrack.thumbnail.isNotEmpty)
        ? heroTrack.thumbnail
        : playlist.thumbnail;
    final heroItemId = (heroTrack != null && heroTrack.thumbnail.isNotEmpty)
        ? heroTrack.id
        : null;

    return LayoutBuilder(
      builder: (context, paneConstraints) {
        final paneWidth = paneConstraints.maxWidth.isFinite
            ? paneConstraints.maxWidth
            : fallbackWidth;
        final isWideHero = paneWidth >= 580;
        final squareSize = isWideHero
            ? (paneWidth / 2).clamp(280.0, 440.0)
            : paneWidth.clamp(240.0, 560.0);
        final heroHeight = squareSize;
        final heroDecodeHeight = (squareSize * dpr).round().clamp(480, 1440);

        Widget buildHeroInfoColumn({required bool centered}) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: centered
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              Text(
                displayTitle,
                key: const Key('detail-playlist-title'),
                textAlign: centered ? TextAlign.center : TextAlign.start,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: centered ? 24 : 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${playlist.tracks.length}곡 · ${_playlistDurations[playlist.tracks] ??= formatTotalTracksDuration(playlist.tracks)}',
                key: const Key('detail-playlist-summary'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 16),
              if (!_isEditingPlaylist)
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: FilledButton.icon(
                          key: const Key('detail-play-button'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.22,
                            ),
                            disabledBackgroundColor: Colors.white.withValues(
                              alpha: 0.12,
                            ),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: playlist.tracks.isEmpty
                              ? null
                              : () => _downloadAndPlay(
                                  playlist.tracks.first,
                                  queue: playlist.tracks,
                                ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 22),
                          label: const Text(
                            '재생',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: FilledButton.icon(
                          key: const Key('detail-shuffle-button'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.22,
                            ),
                            disabledBackgroundColor: Colors.white.withValues(
                              alpha: 0.12,
                            ),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: playlist.tracks.isEmpty
                              ? null
                              : () => _playPlaylistShuffled(playlist),
                          icon: const Icon(Icons.shuffle_rounded, size: 20),
                          label: const Text(
                            '랜덤 재생',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              if (_playlistDownloadProgress[playlist.id] case final dl?) ...[
                const SizedBox(height: 10),
                Text(
                  '전체 다운로드 중 (${dl.done} / ${dl.total})',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          );
        }

        return Stack(
          children: [
            CancelableRefreshIndicator(
              color: replicaAccentColor,
              edgeOffset: topInset,
              onRefresh: () async {
                await _refreshDownloadedTracks();
                if (!isAllSongs) {
                  await _loadPlaylistTracks(
                    playlist,
                    forceRefresh: true,
                    pullToRefresh: true,
                  );
                }
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                controller: _detailScrollController,
                cacheExtent: 600,
                slivers: [
                  SliverToBoxAdapter(
                    child: RepaintBoundary(
                      child: _PlaylistHeroPalette(
                        heroImageUrl,
                        heroItemId,
                        playlist.coverColor,
                        builder: (heroPalette) => SizedBox(
                          height: heroHeight,
                          child: isWideHero
                              ? Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.centerLeft,
                                          end: Alignment.centerRight,
                                          colors: [
                                            heroPalette.mainColor,
                                            heroPalette.mainColor,
                                            heroPalette.deepColor,
                                          ],
                                          stops: const [0.0, 0.50, 1.0],
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      width: squareSize,
                                      height: squareSize,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          CachedCoverImage(
                                            imageUrl: heroImageUrl,
                                            itemId: heroItemId,
                                            highRes: true,
                                            decodeHeight: heroDecodeHeight,
                                            filterQuality: FilterQuality.medium,
                                            fit: BoxFit.cover,
                                            alignment: Alignment.center,
                                            fallback: Container(
                                              color: playlist.coverColor,
                                              alignment: Alignment.center,
                                              child: Icon(
                                                Icons.music_note,
                                                size: 88,
                                                color: Colors.white.withValues(
                                                  alpha: 0.35,
                                                ),
                                              ),
                                            ),
                                          ),
                                          DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.centerLeft,
                                                end: Alignment.centerRight,
                                                colors: [
                                                  Colors.transparent,
                                                  heroPalette.mainColor
                                                      .withValues(alpha: 0.0),
                                                  heroPalette.mainColor
                                                      .withValues(alpha: 0.55),
                                                  heroPalette.mainColor
                                                      .withValues(alpha: 0.90),
                                                  heroPalette.mainColor,
                                                ],
                                                stops: const [
                                                  0.0,
                                                  0.55,
                                                  0.76,
                                                  0.90,
                                                  1.0,
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.transparent,
                                            Colors.transparent,
                                            Colors.black.withValues(
                                              alpha: 0.22,
                                            ),
                                          ],
                                          stops: const [0.0, 0.55, 1.0],
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: topInset + 56,
                                      left: squareSize + 18,
                                      right: 24,
                                      bottom: 20,
                                      child: Align(
                                        alignment: Alignment.bottomLeft,
                                        child: buildHeroInfoColumn(
                                          centered: false,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    CachedCoverImage(
                                      imageUrl: heroImageUrl,
                                      itemId: heroItemId,
                                      highRes: true,
                                      decodeHeight: heroDecodeHeight,
                                      filterQuality: FilterQuality.medium,
                                      fit: BoxFit.cover,
                                      alignment: Alignment.center,
                                      fallback: Container(
                                        color: playlist.coverColor,
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Icons.music_note,
                                          size: 88,
                                          color: Colors.white.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.transparent,
                                            Colors.black.withValues(alpha: 0.0),
                                            Colors.black.withValues(
                                              alpha: 0.48,
                                            ),
                                            Colors.black.withValues(
                                              alpha: 0.75,
                                            ),
                                          ],
                                          stops: const [0.0, 0.50, 0.76, 1.0],
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      left: 16,
                                      right: 16,
                                      bottom: 18,
                                      child: buildHeroInfoColumn(
                                        centered: true,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (!isAllSongs &&
                      (_playlistDownloadProgress.containsKey(playlist.id) ||
                          (_isPlaylistSyncing(playlist.id) &&
                              !_refreshingPlaylistIds.contains(playlist.id))))
                    SliverToBoxAdapter(
                      child: Builder(
                        builder: (context) {
                          final dl = _playlistDownloadProgress[playlist.id];
                          final ratio = (dl != null && dl.total > 0)
                              ? (dl.done / dl.total).clamp(0.0, 1.0)
                              : null;
                          final percent = ratio != null
                              ? (ratio * 100).floor()
                              : null;
                          return Column(
                            key: dl != null
                                ? const Key('detail-playlist-progress-bar')
                                : const Key('detail-playlist-sync-bar'),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LinearProgressIndicator(
                                value: ratio,
                                minHeight: 3,
                                color: replicaAccentColor,
                                backgroundColor: replicaAccentColor.withValues(
                                  alpha: 0.16,
                                ),
                              ),
                              if (dl != null && percent != null)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    6,
                                    16,
                                    4,
                                  ),
                                  child: Text(
                                    '다운로드 중 ${dl.done}/${dl.total} ($percent%)',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  if (isAllSongs && !_isEditingPlaylist)
                    ...() {
                      final activeDownloads = _downloadingTracks
                          .where((t) => _downloadManager.library[t.id] == null)
                          .toList(growable: false);
                      if (activeDownloads.isEmpty) {
                        return const <Widget>[];
                      }
                      return <Widget>[
                        SliverToBoxAdapter(
                          child: Padding(
                            key: const Key('all-songs-downloading-header'),
                            padding: const EdgeInsets.fromLTRB(20, 14, 16, 4),
                            child: Text(
                              '다운로드 중 · ${activeDownloads.length}곡',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: replicaAccentColor,
                                  ),
                            ),
                          ),
                        ),
                        SliverFixedExtentList.builder(
                          itemExtent: 80,
                          itemCount: activeDownloads.length,
                          itemBuilder: (context, index) {
                            final track = activeDownloads[index];
                            final subtitleStyle = Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                );
                            return _buildMediaListRow(
                              context,
                              key: Key('downloading-track-tile-${track.id}'),
                              coverColor: track.coverColor,
                              imageUrl: track.thumbnail,
                              title: track.title,
                              subtitleWidget:
                                  ValueListenableBuilder<
                                    Map<String, UpdateDownloadProgress>
                                  >(
                                    valueListenable:
                                        _downloadManager.downloadProgress,
                                    builder: (_, progressMap, _) {
                                      final prog = progressMap[track.id];
                                      final ratio = prog != null
                                          ? prog.ratio
                                          : 0.0;
                                      final statusText =
                                          prog != null && prog.totalBytes > 0
                                          ? '${(ratio * 100).floor()}%'
                                          : '대기 중';
                                      return Text(
                                        '${track.artist} • $statusText',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: subtitleStyle,
                                      );
                                    },
                                  ),
                              showDivider:
                                  index < activeDownloads.length - 1 ||
                                  playlist.tracks.isNotEmpty,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildTrackDownloadProgressIndicator(
                                    track.id,
                                  ),
                                  Tooltip(
                                    message: '다운로드 취소',
                                    child: InkWell(
                                      key: Key(
                                        'downloading-track-cancel-${track.id}',
                                      ),
                                      customBorder: const CircleBorder(),
                                      onTap: () => _downloadManager
                                          .cancelDownload(track.id),
                                      child: SizedBox(
                                        width: 32,
                                        height: 32,
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () => _downloadManager
                                  .promoteTrackDownload(track.id),
                            );
                          },
                        ),
                      ];
                    }(),
                  if (_isEditingPlaylist)
                    _buildPlaylistEditTracks(canReorder: !isAllSongs)
                  else if (playlist.tracks.isEmpty &&
                      (!isAllSongs || _downloadingTracks.isEmpty))
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isAllSongs
                                ? '다운로드된 곡이 없습니다.\n하단 검색 탭에서 곡을 찾아 재생하세요.'
                                : '아직 추가된 곡이 없습니다. 검색에서 곡을 추가하세요.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    )
                  else
                    SliverFixedExtentList.builder(
                      itemExtent: 80,
                      itemCount: playlist.tracks.length,
                      itemBuilder: (context, index) {
                        final track = _downloadManager.library.resolve(
                          playlist.tracks[index],
                        );
                        final isCurrent = _activeTrack?.id == track.id;
                        return _buildMediaListRow(
                          context,
                          key: Key('track-tile-${track.id}'),
                          coverColor: track.coverColor,
                          imageUrl: track.thumbnail,
                          title: track.title,
                          subtitle: '${track.artist} • ${track.duration}',
                          isDownloaded:
                              _downloadManager.library[track.id] != null,
                          highlighted: isCurrent,
                          showDivider: index < playlist.tracks.length - 1,
                          trailing: _isTrackDownloading(track.id)
                              ? _buildTrackDownloadProgressIndicator(track.id)
                              : _buildTrackContextMenuButton(
                                  context,
                                  track,
                                  queue: playlist.tracks,
                                  playlist: isAllSongs ? null : playlist,
                                ),
                          onTap: () =>
                              _onTrackRowTap(track, queue: playlist.tracks),
                          onLongPress: () =>
                              _enterPlaylistEditMode(playlist, track),
                        );
                      },
                    ),
                  SliverToBoxAdapter(
                    child: SizedBox(height: _dockBottomPadding(context)),
                  ),
                ],
              ),
            ),
            Positioned(
              top: topInset + 12,
              left: 16,
              right: 16,
              child: Semantics(
                explicitChildNodes: true,
                container: true,
                child: Row(
                  children: [
                    ReplicaBackButton(
                      key: const Key('detail-back-button'),
                      tooltip: '뒤로가기',
                      onPressed: _isEditingPlaylist
                          ? (_isSavingPlaylistEdit
                                ? null
                                : _cancelPlaylistEditMode)
                          : () => setState(() => _selectedPlaylistId = null),
                    ),
                    const Spacer(),
                    if (_isEditingPlaylist)
                      _DockCircleButton(
                        key: const Key('detail-edit-confirm'),
                        tooltip: '확정',
                        icon: Icons.check_rounded,
                        iconColor: replicaAccentColor,
                        size: 42,
                        iconSize: 24,
                        onPressed: _isSavingPlaylistEdit
                            ? null
                            : () =>
                                  unawaited(_confirmPlaylistEditMode(playlist)),
                      )
                    else
                      _buildPlaylistContextMenuButton(context, playlist),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMiniPlayerCard(
    BuildContext context, {
    required bool compact,
    required bool split,
    double? dismissTravel,
    ValueChanged<double>? onSwipe,
    VoidCallback? onHorizontalDragStart,
    ValueChanged<double>? onHorizontalDragUpdate,
    void Function(double distance, double velocity)? onHorizontalDragEnd,
  }) {
    final track = _hasMusicDock ? _activeTrack : null;
    final theme = Theme.of(context);
    final iconColor = theme.colorScheme.onSurface;
    final disabledColor = theme.colorScheme.onSurfaceVariant.withValues(
      alpha: 0.35,
    );

    Widget skip({required bool next, required double size}) {
      final available =
          track != null && (next ? _hasNextTrack : _hasPreviousTrack);
      return CossIconButton(
        key: Key(next ? 'mini-player-next' : 'mini-player-previous'),
        tooltip: next ? '다음 곡' : '이전 곡',
        size: size,
        iconSize: 28,
        iconColor: available ? iconColor : disabledColor,
        icon: next ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
        onPressed: available
            ? (next ? _skipToNextTrack : _skipToPreviousTrack)
            : null,
      );
    }

    void open() => _openNowPlayingSheet(split: split);

    final musicDismissTravel = dismissTravel ?? (_dockHeight + 80);
    final dock = _VerticalSwipeArea(
      onSwipe: null,
      onDragUpdate: track == null
          ? null
          : (dy) {
              if (dy <= 0) {
                _musicDismissController.value = 0.0;
                return;
              }
              _musicDismissController.value = (dy / musicDismissTravel).clamp(
                0.0,
                1.0,
              );
            },
      onDragEnd: track == null
          ? null
          : (distance, velocity) {
              if (_musicDismissController.value >= 0.35 ||
                  distance >= 48 ||
                  velocity >= 320) {
                unawaited(
                  _musicDismissController
                      .animateTo(
                        1.0,
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeInCubic,
                      )
                      .then((_) {
                        if (!mounted) return;
                        _musicDismissController.value = 0.0;
                        _dismissMusicDock();
                      }),
                );
              } else if (_musicDismissController.value > 0.0) {
                unawaited(
                  _musicDismissController.animateTo(
                    0.0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                  ),
                );
              }
            },
      child: _FloatingDockCapsule(
        key: const Key('mini-player'),
        height: _dockHeight,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('mini-player-open-sheet'),
            borderRadius: BorderRadius.circular(999),
            onTap: track == null ? null : open,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const cover = 40.0;
                const padding = 10.0;
                const skipSize = 40.0;
                const playSize = 44.0;
                const nextThreshold = padding * 2 + cover + playSize + skipSize;
                const prevThreshold = nextThreshold + skipSize;
                final showNext =
                    !compact || constraints.maxWidth >= nextThreshold - 0.5;
                final showPrevious =
                    !compact || constraints.maxWidth >= prevThreshold - 0.5;
                final fixedWidth =
                    padding * 2 +
                    cover +
                    playSize +
                    (showNext ? skipSize : 0) +
                    (showPrevious ? skipSize : 0);
                final textBudget = (constraints.maxWidth - fixedWidth).clamp(
                  0.0,
                  double.infinity,
                );
                final textLeadingGap = textBudget >= 24
                    ? 12.0
                    : (textBudget >= 8 ? 6.0 : 0.0);
                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: padding),
                  child: Row(
                    children: [
                      if (track != null)
                        _CoverBox(
                          key: const Key('mini-player-cover'),
                          color: track.coverColor,
                          size: cover,
                          radius: 9,
                          imageUrl: track.thumbnail,
                        )
                      else
                        SizedBox.square(
                          key: const Key('mini-player-empty-cover'),
                          dimension: cover,
                          child: Icon(
                            Icons.music_note_rounded,
                            color: disabledColor,
                          ),
                        ),
                      if (compact)
                        const Spacer()
                      else ...[
                        if (textLeadingGap > 0) SizedBox(width: textLeadingGap),
                        Expanded(
                          child: textBudget - textLeadingGap < 4
                              ? const SizedBox.shrink()
                              : track == null
                              ? Text(
                                  '재생 중인 곡 없음',
                                  key: const Key('mini-player-empty-label'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium,
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    Text(
                                      _isDownloadingTrack
                                          ? '${track.artist} • 다운로드 중...'
                                          : track.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            fontSize: 12.5,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                      if (showPrevious) skip(next: false, size: skipSize),
                      CossIconButton(
                        key: const Key('mini-player-toggle'),
                        tooltip: _isPlaying ? '일시정지' : '재생',
                        size: 44,
                        iconSize: 32,
                        iconColor: track == null ? disabledColor : iconColor,
                        icon: track != null && _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        onPressed: track == null ? null : _togglePlayback,
                      ),
                      if (showNext) skip(next: true, size: skipSize),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    final hasHorizontalDrag =
        onSwipe != null ||
        onHorizontalDragStart != null ||
        onHorizontalDragUpdate != null ||
        onHorizontalDragEnd != null;
    return !hasHorizontalDrag
        ? dock
        : _HorizontalSwipeArea(
            onSwipe: onSwipe,
            onDragStart: onHorizontalDragStart,
            onDragUpdate: onHorizontalDragUpdate,
            onDragEnd: onHorizontalDragEnd,
            child: dock,
          );
  }
}

class _AccountPlaylistFeed {
  List<AccountPlaylist> items = const [];
  String? continuation;
  String? emptyMessage;
  String? error;
  bool requested = false;
  bool loading = false;
  bool refreshing = false;
  int generation = 0;
  final Set<String> seenCursors = {};

  void reset({bool keepResults = false}) {
    generation++;
    if (!keepResults) items = const [];
    continuation = null;
    emptyMessage = null;
    error = null;
    requested = false;
    loading = false;
    refreshing = false;
    seenCursors.clear();
  }
}

sealed class _TabStackEntry {
  const _TabStackEntry();
}

final class _PendingChannelEntry extends _TabStackEntry {
  const _PendingChannelEntry(this.videoId, this.title, this.avatar);
  final String videoId;
  final String title;
  final String? avatar;
}

final class _ChannelStackEntry extends _TabStackEntry {
  const _ChannelStackEntry({
    required this.url,
    required this.title,
    this.avatar,
  });

  final String url;
  final String title;
  final String? avatar;
}

final class _PlaylistStackEntry extends _TabStackEntry {
  _PlaylistStackEntry({required this.playlist}) : feed = _VideoFeed();

  final AccountPlaylist playlist;
  final _VideoFeed feed;
}

typedef _ShortsShelf = ({int insertIndex, String title, List<TrackItem> items});

class _VideoFeed {
  _VideoFeed({this.subscriptionUrl});
  final String? subscriptionUrl;
  final storage = PageStorageBucket();
  DateTime? loadedAt;
  void appendUnique(List<TrackItem> added) {
    if (added.isEmpty) return;
    _results = List.unmodifiable([..._results, ...added]);
    _resultIds.addAll(added.map((track) => track.id));
    _homeEntries = null;
  }

  final scroll = ScrollController();
  List<TrackItem> _results = const [];
  Set<String> _resultIds = {};
  List<_ShortsShelf> _shortsShelves = const [];
  List<Object>? _homeEntries;

  List<TrackItem> get results => _results;
  Set<String> get resultIds => _resultIds;
  set results(List<TrackItem> value) {
    _results = value;
    _resultIds = {for (final track in value) track.id};
    _homeEntries = null;
  }

  List<_ShortsShelf> get shortsShelves => _shortsShelves;
  set shortsShelves(List<_ShortsShelf> value) {
    _shortsShelves = value;
    _homeEntries = null;
  }

  List<Object> get homeEntries {
    if (_shortsShelves.isEmpty) return _results;
    return _homeEntries ??= _mergeHomeEntries();
  }

  List<Object> _mergeHomeEntries() {
    final shelvesByIndex = <int, List<_ShortsShelf>>{};
    for (final shelf in _shortsShelves) {
      final index = shelf.insertIndex.clamp(0, _results.length);
      shelvesByIndex.putIfAbsent(index, () => []).add(shelf);
    }
    return [
      for (var index = 0; index <= _results.length; index++) ...[
        ...?shelvesByIndex[index],
        if (index < _results.length) _results[index],
      ],
    ];
  }

  String? continuation;
  final seenCursors = <String>{};
  String? error;
  String? emptyMessage;
  int generation = 0;
  bool loading = false;
  bool refreshing = false;
  bool requested = false;

  void reset({bool keepResults = false}) {
    generation++;
    if (!keepResults) {
      results = const [];
      shortsShelves = const [];
    }
    continuation = null;
    seenCursors.clear();
    error = null;
    emptyMessage = null;
    loading = false;
    refreshing = false;
    requested = false;
  }
}

class _VideoPictureInPicture extends StatefulWidget {
  const _VideoPictureInPicture({
    required this.session,
    required this.surface,
    required this.onOpen,
    required this.onClose,
    this.onSwipe,
    this.onHorizontalDragStart,
    this.onHorizontalDragUpdate,
    this.onHorizontalDragEnd,
    this.onDragOpenUpdate,
    this.onDragOpenEnd,
    this.onPinchStart,
    this.onPinchUpdate,
    this.onPinchEnd,
  });

  final VideoWatchSession session;
  final Widget surface;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final ValueChanged<double>? onSwipe;
  final VoidCallback? onHorizontalDragStart;
  final ValueChanged<double>? onHorizontalDragUpdate;
  final void Function(double distance, double velocity)? onHorizontalDragEnd;
  final ValueChanged<double>? onDragOpenUpdate;
  final void Function(double distance, double velocity)? onDragOpenEnd;
  final VoidCallback? onPinchStart;
  final ValueChanged<double>? onPinchUpdate;
  final VoidCallback? onPinchEnd;

  @override
  State<_VideoPictureInPicture> createState() => _VideoPictureInPictureState();
}

class _VideoPictureInPictureState extends State<_VideoPictureInPicture> {
  final Map<int, Offset> _pointers = {};
  double? _initialPinchDistance;
  bool _pinchActive = false;
  bool _pinchOccurred = false;

  bool get _gesturesBlocked => _pinchActive || _pinchOccurred;

  void _onPointerDown(PointerDownEvent event) {
    _pointers[event.pointer] = event.position;
    if (_pointers.length == 1) {
      _pinchOccurred = false;
    } else if (_pointers.length == 2) {
      final pts = _pointers.values.toList(growable: false);
      final dist = (pts[0] - pts[1]).distance;
      if (dist > 1) {
        _initialPinchDistance = dist;
        _pinchActive = true;
        _pinchOccurred = true;
        widget.onPinchStart?.call();
      }
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.position;
    if (_pointers.length >= 2 && _initialPinchDistance != null) {
      final pts = _pointers.values.toList(growable: false);
      final dist = (pts[0] - pts[1]).distance;
      if (_initialPinchDistance! > 1 && dist > 1) {
        widget.onPinchUpdate?.call(dist / _initialPinchDistance!);
      }
    }
  }

  void _onPointerUpOrCancel(int pointer) {
    _pointers.remove(pointer);
    if (_pointers.length < 2 && _initialPinchDistance != null) {
      _initialPinchDistance = null;
      widget.onPinchEnd?.call();
    }
    if (_pointers.isEmpty) {
      _pinchActive = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pip = _VerticalSwipeArea(
      onSwipe: (direction) {
        if (_gesturesBlocked) return;
        if (direction > 0) widget.onClose();
      },
      onDragUpdate: widget.onDragOpenUpdate == null
          ? null
          : (dy) {
              if (_gesturesBlocked) return;
              widget.onDragOpenUpdate!(dy);
            },
      onDragEnd: widget.onDragOpenEnd == null
          ? null
          : (distance, velocity) {
              if (_gesturesBlocked) return;
              widget.onDragOpenEnd!(distance, velocity);
            },
      child: Semantics(
        label: '영상 PiP',
        button: true,
        onTap: widget.onOpen,
        onDismiss: widget.onClose,
        child: AspectRatio(
          key: const Key('video-pip'),
          aspectRatio: 16 / 9,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(child: widget.surface),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (!_gesturesBlocked) widget.onOpen();
                  },
                ),
                Positioned(
                  left: 4,
                  top: 4,
                  child: VideoPlaybackButton(
                    session: widget.session,
                    compact: true,
                  ),
                ),
                Positioned(
                  right: 4,
                  top: 4,
                  child: IconButton.filledTonal(
                    tooltip: 'PiP 닫기',
                    onPressed: widget.onClose,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: .27),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.square(32),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final handle = widget.onSwipe;
    final hasHorizontal =
        handle != null ||
        widget.onHorizontalDragStart != null ||
        widget.onHorizontalDragUpdate != null ||
        widget.onHorizontalDragEnd != null;
    final body = !hasHorizontal
        ? pip
        : _HorizontalSwipeArea(
            onSwipe: handle == null
                ? null
                : (direction) {
                    if (_gesturesBlocked) return;
                    handle(direction);
                  },
            onDragStart: widget.onHorizontalDragStart == null
                ? null
                : () {
                    if (_gesturesBlocked) return;
                    widget.onHorizontalDragStart!();
                  },
            onDragUpdate: widget.onHorizontalDragUpdate == null
                ? null
                : (dx) {
                    if (_gesturesBlocked) return;
                    widget.onHorizontalDragUpdate!(dx);
                  },
            onDragEnd: widget.onHorizontalDragEnd == null
                ? null
                : (distance, velocity) {
                    if (_gesturesBlocked) return;
                    widget.onHorizontalDragEnd!(distance, velocity);
                  },
            child: pip,
          );
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: (event) => _onPointerUpOrCancel(event.pointer),
      onPointerCancel: (event) => _onPointerUpOrCancel(event.pointer),
      child: body,
    );
  }
}

class _VerticalSwipeArea extends StatefulWidget {
  const _VerticalSwipeArea({
    required this.child,
    required this.onSwipe,
    this.onDragUpdate,
    this.onDragEnd,
  });

  final Widget child;
  final ValueChanged<double>? onSwipe;
  final ValueChanged<double>? onDragUpdate;
  final void Function(double distance, double velocity)? onDragEnd;

  @override
  State<_VerticalSwipeArea> createState() => _VerticalSwipeAreaState();
}

class _VerticalSwipeAreaState extends State<_VerticalSwipeArea> {
  double _distance = 0;

  bool get _enabled =>
      widget.onSwipe != null ||
      widget.onDragUpdate != null ||
      widget.onDragEnd != null;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onVerticalDragStart: !_enabled ? null : (_) => _distance = 0,
    onVerticalDragUpdate: !_enabled
        ? null
        : (details) {
            _distance += details.delta.dy;
            widget.onDragUpdate?.call(_distance);
          },
    onVerticalDragEnd: !_enabled
        ? null
        : (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (widget.onDragEnd != null) {
              widget.onDragEnd!(_distance, velocity);
              return;
            }
            if (_distance.abs() >= 30 || velocity.abs() >= 220) {
              widget.onSwipe!(_distance.abs() >= 30 ? _distance : velocity);
            }
          },
    child: widget.child,
  );
}

class _HorizontalSwipeArea extends StatefulWidget {
  const _HorizontalSwipeArea({
    required this.child,
    this.onSwipe,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
  });

  final Widget child;
  final ValueChanged<double>? onSwipe;
  final VoidCallback? onDragStart;
  final ValueChanged<double>? onDragUpdate;
  final void Function(double distance, double velocity)? onDragEnd;

  @override
  State<_HorizontalSwipeArea> createState() => _HorizontalSwipeAreaState();
}

class _HorizontalSwipeAreaState extends State<_HorizontalSwipeArea> {
  double _distance = 0;

  bool get _enabled =>
      widget.onSwipe != null ||
      widget.onDragStart != null ||
      widget.onDragUpdate != null ||
      widget.onDragEnd != null;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onHorizontalDragStart: !_enabled
        ? null
        : (_) {
            _distance = 0;
            widget.onDragStart?.call();
          },
    onHorizontalDragUpdate: !_enabled
        ? null
        : (details) {
            _distance += details.delta.dx;
            widget.onDragUpdate?.call(_distance);
          },
    onHorizontalDragEnd: !_enabled
        ? null
        : (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (widget.onDragEnd != null) {
              widget.onDragEnd!(_distance, velocity);
              return;
            }
            final direction = _distance.abs() >= 48 ? _distance : velocity;
            if (_distance.abs() >= 48 || velocity.abs() >= 260) {
              widget.onSwipe?.call(direction);
            }
          },
    child: widget.child,
  );
}

class _DockCircleSurface extends StatelessWidget {
  const _DockCircleSurface({
    required this.size,
    required this.child,
    this.accentActive = false,
  });
  final double size;
  final Widget child;
  final bool accentActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return SizedBox.square(
      dimension: size,
      child: ReplicaButtonSurface(
        color: accentActive
            ? replicaAccentColor
            : (isDark ? theme.colorScheme.surfaceContainerHigh : Colors.white),
        shape: CircleBorder(
          side: accentActive
              ? BorderSide.none
              : BorderSide(
                  color: isDark
                      ? theme.colorScheme.outline
                      : const Color(0x14000000),
                ),
        ),
        child: child,
      ),
    );
  }
}

class _DockCircleButton extends StatelessWidget {
  const _DockCircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.iconColor,
    this.size = 42,
    this.iconSize = 22,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? iconColor;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final button = _DockCircleSurface(
      size: size,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: iconSize,
              color: onPressed == null
                  ? Theme.of(context).colorScheme.onSurface
                        .withValues(alpha: 0.35)
                  : (iconColor ?? replicaAccentColor),
            ),
          ),
        ),
      ),
    );
    if (tooltip == null) {
      return button;
    }
    return Tooltip(message: tooltip!, child: button);
  }
}

class _FloatingDockCapsule extends StatelessWidget {
  const _FloatingDockCapsule({
    super.key,
    required this.height,
    required this.child,
    this.padding = EdgeInsets.zero,
  });
  final double height;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return SizedBox(
      height: height,
      child: ReplicaButtonSurface(
        shape: StadiumBorder(
          side: BorderSide(
            color: isDark ? theme.colorScheme.outline : const Color(0x14000000),
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

List<ReplicaWindowAction> _settingsWindowActions(
  BuildContext context,
  VoidCallback? onConfirm, {
  Key? confirmKey,
  VoidCallback? onCancel,
  Key? cancelKey,
}) => [
  ReplicaWindowAction(
    key: cancelKey,
    label: '취소',
    onPressed: onCancel ?? () => Navigator.of(context).pop(),
  ),
  ReplicaWindowAction(key: confirmKey, label: '확인', onPressed: onConfirm),
];

class _CreatePlaylistWindow extends StatefulWidget {
  const _CreatePlaylistWindow();

  @override
  State<_CreatePlaylistWindow> createState() => _CreatePlaylistWindowState();
}

class _CreatePlaylistWindowState extends State<_CreatePlaylistWindow> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ReplicaActionWindow(
      title: const Text('새 음악 재생목록'),
      content: TextField(
        key: const Key('create-playlist-input'),
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          hintText: '음악 재생목록 이름 입력',
          helperText: 'YouTube 저장 시 전용 접미사가 자동 관리됩니다.',
          filled: true,
          fillColor: theme.colorScheme.surfaceContainer,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: theme.colorScheme.outline),
          ),
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        ReplicaWindowAction(
          label: '취소',
          onPressed: () => Navigator.of(context).pop(),
        ),
        ReplicaWindowAction(
          key: const Key('create-playlist-confirm'),
          label: '만들기',
          onPressed: () => Navigator.of(context).pop(_controller.text),
        ),
      ],
    );
  }
}

class _CoverBox extends StatelessWidget {
  const _CoverBox({
    super.key,
    required this.color,
    required this.size,
    this.radius = 8,
    this.imageUrl,
  });

  final Color color;
  final double size;
  final double radius;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note,
        color: Colors.white.withValues(alpha: 0.9),
        size: size * 0.45,
      ),
    );
    final url = imageUrl?.trim() ?? '';
    if (!url.startsWith('https://')) {
      return fallback;
    }
    final decodeHeight = (size * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(64, 240);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: SizedBox.expand(
          child: CachedCoverImage(
            imageUrl: url,
            fallback: fallback,
            decodeHeight: decodeHeight,
            filterQuality: FilterQuality.low,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}

class _PlaylistHeroPalette extends StatefulWidget {
  _PlaylistHeroPalette(
    this.url,
    this.itemId,
    this.fallback, {
    required this.builder,
  }) : super(key: ValueKey((url, itemId)));
  final String url;
  final String? itemId;
  final Color fallback;
  final Widget Function(CoverPalette) builder;
  @override
  State<_PlaylistHeroPalette> createState() => _PlaylistHeroPaletteState();
}

class _PlaylistHeroPaletteState extends State<_PlaylistHeroPalette> {
  CoverPalette? palette;
  @override
  void initState() {
    super.initState();
    final url = widget.url.trim();
    if (!url.startsWith('https://')) return;
    final key = 'playlist:${widget.itemId ?? ''}:$url';
    final cache = ThumbnailCache.instance;
    palette = cache.lookupPaletteSync(key);
    if (palette == null) {
      cache.extractPalette(url: url, itemId: widget.itemId, cacheKey: key).then(
        (value) {
          if (mounted && value != null) setState(() => palette = value);
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(palette ?? CoverPalette.fromBase(widget.fallback));
}

class _SaveVideoWindow extends StatefulWidget {
  const _SaveVideoWindow({required this.loadTargets});

  final Future<List<Map<String, dynamic>>?> Function() loadTargets;

  @override
  State<_SaveVideoWindow> createState() => _SaveVideoWindowState();
}

class _SaveVideoWindowState extends State<_SaveVideoWindow> {
  final _selected = <String>{};
  List<Map<String, dynamic>>? _targets;
  bool _loading = true;
  bool _failed = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_fetch());
  }

  Future<void> _fetch() async {
    final id = ++_requestId;
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final targets = await widget.loadTargets();
      if (!mounted || id != _requestId) return;
      if (targets == null) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _targets = targets;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    return ReplicaActionWindow(
      title: const Text('재생목록에 저장'),
      content: _loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              ),
            )
          : _failed
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('저장할 재생목록을 불러오지 못했습니다.'),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => unawaited(_fetch()),
                  child: const Text('다시 시도'),
                ),
              ],
            )
          : (targets == null || targets.isEmpty)
          ? const Text('저장할 수 있는 재생목록이 없습니다.')
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final target in targets)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${target['title'] ?? ''}'),
                    subtitle: target['contains_video'] == true
                        ? const Text('이미 저장됨')
                        : null,
                    value:
                        target['contains_video'] == true ||
                        _selected.contains(target['id']),
                    onChanged: target['contains_video'] == true
                        ? null
                        : (value) => setState(() {
                            final id = target['id'] as String;
                            if (value == true) {
                              _selected.add(id);
                            } else {
                              _selected.remove(id);
                            }
                          }),
                  ),
              ],
            ),
      actions: [
        ReplicaWindowAction(
          label: '취소',
          onPressed: () => Navigator.of(context).pop(),
        ),
        ReplicaWindowAction(
          label: '저장',
          onPressed: _loading || _failed || _selected.isEmpty
              ? null
              : () => Navigator.of(context).pop(Set<String>.of(_selected)),
        ),
      ],
    );
  }
}

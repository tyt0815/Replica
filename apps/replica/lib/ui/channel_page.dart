import 'dart:async';

import 'package:flutter/material.dart';

import 'video_network_image.dart';

import '../core/replica_music_core.dart';
import '../core/backend_request_scope.dart';
import '../models/account_playlist.dart';
import '../models/library_models.dart';
import '../theme/replica_theme.dart';
import 'account_playlist_card.dart';
import 'cancelable_refresh_indicator.dart';
import 'channel_post_images.dart';
import 'replica_back_button.dart';
import 'replica_window.dart';
import 'video_feed_card.dart';

typedef _ChannelTab = ({String title, String? url, bool home, bool selected});
typedef _ChannelChip = ({String title, String? token, bool selected});

class _ChannelSection {
  _ChannelSection({
    required this.title,
    required this.layout,
    required this.items,
  });

  final String? title;
  final String layout;
  final List<Map<String, dynamic>> items;
  late final List<TrackItem?> _itemTracks = List<TrackItem?>.filled(
    items.length,
    null,
  );
  List<TrackItem>? _videoTracks;

  TrackItem trackAt(int index) =>
      _itemTracks[index] ??= TrackItem.fromCoreJson(items[index]);

  List<TrackItem> get videoTracks =>
      _videoTracks ??= List<TrackItem>.unmodifiable([
        for (var i = 0; i < items.length; i++)
          if ((items[i]['kind'] as String? ?? 'video') == 'video') trackAt(i),
      ]);
}

typedef _ChannelPost = ({
  String id,
  String author,
  String avatar,
  String published,
  String text,
  String likes,
  String commentsCount,
  List<String> images,
});

const String _postsTabSentinel = '__channel_posts__';

typedef _ChannelTabState = ({
  List<_ChannelChip> chips,
  List<_ChannelSection> sections,
  List<_ChannelPost> posts,
  String? continuation,
  Set<String> seenCursors,
  String? error,
  String? emptyMessage,
});

class _ChannelTabsHeader extends SliverPersistentHeaderDelegate {
  _ChannelTabsHeader({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  double get minExtent => 53;

  @override
  double get maxExtent => 53;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(color: color, child: child);

  @override
  bool shouldRebuild(_ChannelTabsHeader oldDelegate) =>
      color != oldDelegate.color || child != oldDelegate.child;
}

class ChannelPage extends StatefulWidget {
  const ChannelPage({
    super.key,
    required this.core,
    required this.url,
    required this.initialTitle,
    this.initialAvatar,
    this.webSession,
    required this.bottomPadding,
    required this.onBack,
    required this.onSelectVideo,
    this.onVideoMenu,
    required this.onSelectPlaylist,
    this.onPlaylistMenu,
    required this.onSelectChannel,
    this.onOpenUrl,
    this.onShowDialog,
  });

  final ReplicaMusicCoreBridge core;
  final String url;
  final String initialTitle;
  final String? initialAvatar;
  final Map<String, dynamic>? webSession;
  final double bottomPadding;
  final VoidCallback onBack;
  final ValueChanged<TrackItem> onSelectVideo;
  final void Function(
    BuildContext anchorContext,
    TrackItem track,
    List<TrackItem> queue,
  )?
  onVideoMenu;
  final ValueChanged<AccountPlaylist> onSelectPlaylist;
  final void Function(BuildContext anchorContext, AccountPlaylist playlist)?
  onPlaylistMenu;
  final void Function(String url, String title, String? avatar) onSelectChannel;
  final ValueChanged<String>? onOpenUrl;
  final Future<void> Function(WidgetBuilder builder)? onShowDialog;

  @override
  State<ChannelPage> createState() => _ChannelPageState();
}

class _ChannelPageState extends State<ChannelPage> {
  late final _requests = BackendRequestScope(widget.core);
  final Map<String, _ChannelTabState> _tabStates = {};
  PageController? _pages;
  List<_ChannelTab> _tabs = const [];
  List<_ChannelTab> _cachedPageTabs = const [];
  List<_ChannelTab> get _pageTabs => _cachedPageTabs;

  void _setTabs(List<_ChannelTab> tabs) {
    _tabs = tabs;
    _cachedPageTabs = tabs
        .where((tab) => tab.url != null)
        .toList(growable: false);
  }

  _ChannelTabState _snapshotCurrentTabState() => (
    chips: _chips,
    sections: _sections,
    posts: _posts,
    continuation: _continuation,
    seenCursors: Set.of(_seenCursors),
    error: _error,
    emptyMessage: _emptyMessage,
  );

  void _selectTab(String url) {
    if (url == _activeTabUrl) return;
    final currentUrl = _activeTabUrl;
    if (currentUrl != null && (!_loading || _refreshing)) {
      _tabStates[currentUrl] = _snapshotCurrentTabState();
    }
    final cached = _tabStates[url];
    if (cached == null) {
      unawaited(_loadPage(url: url));
      return;
    }
    ++_generation;
    setState(() {
      _activeTabUrl = url;
      _chips = cached.chips;
      _sections = cached.sections;
      _posts = cached.posts;
      _continuation = cached.continuation;
      _seenCursors
        ..clear()
        ..addAll(cached.seenCursors);
      _error = cached.error;
      _emptyMessage = cached.emptyMessage;
      _loading = false;
      _refreshing = false;
      _loadingMore = false;
    });
  }

  void _goToTab(String url) {
    final index = _pageTabs.indexWhere((tab) => tab.url == url);
    if (index < 0 || _pages == null || !_pages!.hasClients) return;
    unawaited(
      _pages!.animateToPage(
        index,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  String? _title;
  String? _line1;
  String? _line2;
  String? _avatar;
  String? _banner;
  String? _channelId;
  bool? _subscribed;
  bool _updatingSubscription = false;
  String? _description;
  String? _linksSummary;
  String? _aboutToken;
  String? _postsTitle;
  String? _postsParams;
  List<_ChannelPost> _posts = const [];
  final Set<String> _expandedPostIds = {};

  String? _activeTabUrl;
  List<_ChannelChip> _chips = const [];
  List<_ChannelSection> _sections = const [];
  String? _continuation;
  final Set<String> _seenCursors = {};
  bool _loading = true;
  bool _headerLoaded = false;
  bool _refreshing = false;
  bool _loadingMore = false;
  String? _error;
  String? _emptyMessage;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _title = widget.initialTitle;
    _avatar = widget.initialAvatar;
    _activeTabUrl = widget.url;
    unawaited(_loadPage(url: widget.url, resetHeader: true));
  }

  @override
  void didUpdateWidget(ChannelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _tabStates.clear();
      _pages?.dispose();
      _pages = null;
      _title = widget.initialTitle;
      _avatar = widget.initialAvatar;
      _banner = null;
      _line1 = null;
      _line2 = null;
      _channelId = null;
      _subscribed = null;
      _description = null;
      _linksSummary = null;
      _aboutToken = null;
      _postsTitle = null;
      _postsParams = null;
      _posts = const [];
      _expandedPostIds.clear();
      _headerLoaded = false;
      _setTabs(const []);
      _activeTabUrl = widget.url;
      unawaited(_loadPage(url: widget.url, resetHeader: true));
    }
  }

  @override
  void dispose() {
    _requests.cancelAll();
    _pages?.dispose();
    super.dispose();
  }

  Future<void> _loadPage({
    required String url,
    String? continuation,
    bool resetHeader = false,
    bool pullToRefresh = false,
  }) async {
    final gen = ++_generation;
    setState(() {
      _loading = true;
      _refreshing = pullToRefresh;
      _loadingMore = false;
      _error = null;
      _emptyMessage = null;
      _activeTabUrl = url;
      if (!pullToRefresh) {
        _sections = const [];
        _posts = const [];
        _chips = const [];
      }
      _continuation = null;
      _seenCursors.clear();
    });
    if (url == _postsTabSentinel) {
      await _loadPosts(gen: gen, append: false);
      return;
    }
    try {
      final data = await _requests.run('page', {
        'op': 'channel_page',
        'url': url,
        'continuation': ?continuation,
        if (widget.webSession != null) 'session': widget.webSession,
      });
      if (!mounted || gen != _generation) return;
      _applyResponse(data, append: false);
    } catch (_) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _loading = false;
        _refreshing = false;
        _error = '채널 정보를 불러오지 못했습니다.';
      });
    }
  }

  Future<void> _loadPosts({required int gen, required bool append}) async {
    final id =
        _channelId ??
        widget.url
            .replaceFirst('/channel/', '')
            .split('/')
            .first
            .split('?')
            .first;
    final cursor = append ? _continuation : null;
    try {
      final data = await _requests.run('page', {
        'op': 'channel_posts',
        'channel_id': id,
        if (!append && _postsParams != null) 'params': _postsParams,
        'continuation': ?cursor,
        if (widget.webSession != null) 'session': widget.webSession,
      });
      if (!mounted || gen != _generation) return;
      final parsed = (data['posts'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (p) => (
              id: '${p['id'] ?? ''}',
              author: '${p['author'] ?? _title ?? ''}',
              avatar: '${p['avatar'] ?? _avatar ?? ''}',
              published: '${p['published'] ?? ''}',
              text: '${p['text'] ?? ''}',
              likes: '${p['likes'] ?? ''}',
              commentsCount: '${p['comments_count'] ?? ''}',
              images: (p['images'] as List<dynamic>? ?? const [])
                  .whereType<String>()
                  .where((u) => u.isNotEmpty)
                  .toList(growable: false),
            ),
          )
          .where((p) => p.id.isNotEmpty)
          .toList(growable: false);
      final nextCursor = data['continuation'] as String?;
      setState(() {
        _posts = append ? [..._posts, ...parsed] : parsed;
        _chips = const [];
        _continuation =
            nextCursor != null &&
                nextCursor.isNotEmpty &&
                _seenCursors.add(nextCursor)
            ? nextCursor
            : null;
        _loading = false;
        _refreshing = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _loading = false;
        _refreshing = false;
        _loadingMore = false;
        if (!append) _error = '게시물을 불러오지 못했습니다.';
      });
    }
  }

  Future<void> _loadMore() async {
    final cursor = _continuation;
    final url = _activeTabUrl ?? widget.url;
    if (cursor == null || _loadingMore) return;
    final gen = _generation;
    setState(() => _loadingMore = true);
    if (url == _postsTabSentinel) {
      await _loadPosts(gen: gen, append: true);
      return;
    }
    try {
      final data = await _requests.run('page', {
        'op': 'channel_page',
        'url': url,
        'continuation': cursor,
        if (widget.webSession != null) 'session': widget.webSession,
      });
      if (!mounted || gen != _generation) return;
      _applyResponse(data, append: true);
    } catch (_) {
      if (!mounted || gen != _generation) return;
      setState(() => _loadingMore = false);
    }
  }

  void _applyResponse(Map<String, dynamic> data, {required bool append}) {
    final header = data['header'];
    final tabsRaw = (data['tabs'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (t) => (
            title: '${t['title'] ?? ''}',
            url: t['url'] as String?,
            home: t['home'] == true,
            selected: t['selected'] == true,
          ),
        )
        .where((t) => t.title.isNotEmpty)
        .toList(growable: false);
    final rawChips = [
      ...(data['sort'] as List<dynamic>? ?? const []),
      ...(data['chips'] as List<dynamic>? ?? const []),
    ];
    final chipsParsed = rawChips
        .whereType<Map<String, dynamic>>()
        .map(
          (c) => (
            title: '${c['title'] ?? ''}',
            token: c['token'] as String?,
            selected: c['selected'] == true,
          ),
        )
        .where((c) => c.title.isNotEmpty)
        .toList(growable: false);
    final sectionsParsed = (data['sections'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (s) => _ChannelSection(
            title: s['title'] as String?,
            layout: '${s['layout'] ?? 'list'}',
            items: (s['items'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList(growable: false),
          ),
        )
        .where((s) => s.items.isNotEmpty)
        .toList(growable: false);

    final extra = data['extra'];
    final nextCursor = data['continuation'] as String?;
    setState(() {
      if (header is Map<String, dynamic>) {
        _title = (header['title'] as String?)?.trim().isNotEmpty == true
            ? header['title'] as String
            : _title;
        _line1 = header['line1'] as String? ?? _line1;
        _line2 = header['line2'] as String? ?? _line2;
        if ((header['avatar'] as String?)?.isNotEmpty == true) {
          _avatar = header['avatar'] as String;
        }
        if ((header['banner'] as String?)?.isNotEmpty == true) {
          _banner = header['banner'] as String;
        }
        _channelId = header['channel_id'] as String? ?? _channelId;
        if (header.containsKey('subscribed')) {
          _subscribed = header['subscribed'] as bool?;
        }
      }
      if (extra is Map<String, dynamic>) {
        if ((extra['description'] as String?)?.isNotEmpty == true) {
          _description = extra['description'] as String;
        }
        if ((extra['links_summary'] as String?)?.isNotEmpty == true) {
          _linksSummary = extra['links_summary'] as String;
        }
        if ((extra['about_token'] as String?)?.isNotEmpty == true) {
          _aboutToken = extra['about_token'] as String;
        }
        if ((extra['posts_title'] as String?)?.isNotEmpty == true) {
          _postsTitle = extra['posts_title'] as String;
        }
        if ((extra['posts_params'] as String?)?.isNotEmpty == true) {
          _postsParams = extra['posts_params'] as String;
        }
      }
      if (tabsRaw.isNotEmpty) {
        final mergedTabs = [...tabsRaw];
        final hasPosts = mergedTabs.any(
          (t) =>
              t.url == _postsTabSentinel ||
              t.title == '게시물' ||
              t.title.toLowerCase() == 'posts' ||
              t.title.toLowerCase() == 'community',
        );
        if (!hasPosts && _postsTitle != null) {
          mergedTabs.add((
            title: _postsTitle!,
            url: _postsTabSentinel,
            home: false,
            selected: false,
          ));
        }
        _setTabs(mergedTabs);
        final selectedTab = tabsRaw.where((t) => t.selected).firstOrNull;
        if (_pages == null) {
          if (selectedTab?.url != null) _activeTabUrl = selectedTab!.url;
          final index = _pageTabs.indexWhere((tab) => tab.url == _activeTabUrl);
          _pages = PageController(initialPage: index < 0 ? 0 : index);
        }
      }
      if (!append || chipsParsed.isNotEmpty) {
        if (!append) _chips = chipsParsed;
      }
      if (append) {
        _sections = [..._sections, ...sectionsParsed];
      } else {
        _sections = sectionsParsed;
      }
      _continuation =
          nextCursor != null &&
              nextCursor.isNotEmpty &&
              _seenCursors.add(nextCursor)
          ? nextCursor
          : null;
      _emptyMessage = data['empty_message'] as String? ?? _emptyMessage;
      _headerLoaded = true;
      _loading = false;
      _refreshing = false;
      _loadingMore = false;
    });
  }

  Future<void> _openAboutDialog() async {
    final id =
        _channelId ??
        widget.url
            .replaceFirst('/channel/', '')
            .split('/')
            .first
            .split('?')
            .first;
    Widget buildDialog(BuildContext dialogContext) => _ChannelAboutDialog(
      core: widget.core,
      channelId: id,
      title: _title ?? '',
      fallbackDescription: _description,
      aboutToken: _aboutToken,
      webSession: widget.webSession,
      onOpenUrl: widget.onOpenUrl,
    );
    final showCustom = widget.onShowDialog;
    if (showCustom != null) {
      await showCustom(buildDialog);
    } else {
      await showReplicaWindow<void>(context: context, builder: buildDialog);
    }
  }

  Future<void> _toggleSubscribe() async {
    final id = _channelId;
    final current = _subscribed;
    if (id == null || current == null || _updatingSubscription) return;
    setState(() => _updatingSubscription = true);
    try {
      await _requests.run('subscribe', {
        'op': 'subscribe_video_channel',
        'channel_id': id,
        'subscribe': !current,
        if (widget.webSession != null) 'session': widget.webSession,
      });
      if (mounted && _channelId == id) {
        setState(() => _subscribed = !current);
      }
    } catch (_) {
    } finally {
      if (mounted && _channelId == id) {
        setState(() => _updatingSubscription = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      key: const Key('channel-page'),
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        bottom: false,
        child: ReplicaFloatingBackOverlay(
          buttonKey: const Key('channel-page-back'),
          tooltip: '뒤로',
          onBack: widget.onBack,
          child: !_headerLoaded && _loading && _error == null
              ? const Center(
                  key: Key('channel-page-initial-loading'),
                  child: CircularProgressIndicator(color: replicaAccentColor),
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 56),
                  child: NestedScrollView(
                    headerSliverBuilder: (context, innerBoxIsScrolled) => [
                      SliverToBoxAdapter(child: _buildHeader(theme, isDark)),
                      if (_tabs.isNotEmpty)
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _ChannelTabsHeader(
                            color: theme.scaffoldBackgroundColor,
                            child: _buildTabs(theme),
                          ),
                        ),
                    ],
                    body: _pages == null || _pageTabs.isEmpty
                        ? _buildTabScroll(context, _activeTabUrl ?? widget.url)
                        : PageView.builder(
                            key: const Key('channel-tab-pages'),
                            controller: _pages,
                            itemCount: _pageTabs.length,
                            onPageChanged: (index) =>
                                _selectTab(_pageTabs[index].url!),
                            itemBuilder: (context, index) =>
                                _buildTabScroll(context, _pageTabs[index].url!),
                          ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildTabScroll(BuildContext context, String url) {
    final theme = Theme.of(context);
    final active = url == _activeTabUrl;
    final state = active ? null : _tabStates[url];
    final chips = active ? _chips : (state?.chips ?? const <_ChannelChip>[]);
    final sections = active
        ? _sections
        : (state?.sections ?? const <_ChannelSection>[]);
    final posts = active ? _posts : (state?.posts ?? const <_ChannelPost>[]);
    final loading = active ? (_loading && !_refreshing) : state == null;
    final loadingMore = active && _loadingMore && !_refreshing;
    final error = active ? _error : state?.error;
    final emptyMessage = active ? _emptyMessage : state?.emptyMessage;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        final threshold = (notification.metrics.viewportDimension * 0.85).clamp(
          220.0,
          960.0,
        );
        if (active &&
            notification.depth == 0 &&
            notification.metrics.extentAfter < threshold &&
            !_loading &&
            !_loadingMore &&
            _error == null &&
            _continuation != null) {
          unawaited(_loadMore());
        }
        return false;
      },
      child: CancelableRefreshIndicator(
        indicatorKey: ValueKey('channel-refresh-$url'),
        onRefresh: () => _loadPage(url: url, pullToRefresh: true),
        child: CustomScrollView(
          key: PageStorageKey(url),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (chips.isNotEmpty)
              SliverToBoxAdapter(child: _buildChips(theme, chips, url)),
            if (loading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (error != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: TextButton(
                      onPressed: () => unawaited(_loadPage(url: url)),
                      child: Text('$error 다시 시도'),
                    ),
                  ),
                ),
              )
            else if (url == _postsTabSentinel)
              if (posts.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '표시할 게시물이 없습니다.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildPostCard(theme, posts[index]),
                    childCount: posts.length,
                  ),
                )
            else if (sections.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    emptyMessage ?? '표시할 콘텐츠가 없습니다.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (final section in sections) ...[
                if (section.title?.isNotEmpty == true)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                      child: Text(
                        section.title!,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: ReplicaFontSize.sectionTitle,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                if (Uri.tryParse(url)?.pathSegments.lastOrNull == 'shorts')
                  _buildShortsGridSliver(context, section)
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final item = section.items[index];
                      final kind = item['kind'] as String? ?? 'video';
                      if (kind == 'playlist') {
                        final rawSubtitle = '${item['subtitle'] ?? ''}'.trim();
                        final subtitle = rawSubtitle.isEmpty
                            ? '$_title · 재생목록'
                            : rawSubtitle;
                        final playlist = AccountPlaylist(
                          id: '${item['id'] ?? ''}',
                          title: '${item['title'] ?? ''}',
                          url: '${item['url'] ?? ''}',
                          subtitle: subtitle,
                          thumbnail: '${item['thumbnail'] ?? ''}',
                          itemCount: '${item['item_count'] ?? ''}',
                        );
                        return AccountPlaylistCard(
                          playlist: playlist,
                          title: playlist.title,
                          radius: VideoAppearance.radiusOf(context),
                          trailing: widget.onPlaylistMenu == null
                              ? const SizedBox.shrink()
                              : Builder(
                                  builder: (anchorContext) => IconButton(
                                    tooltip: '재생목록 메뉴',
                                    color: theme.colorScheme.onSurface,
                                    icon: const Icon(Icons.more_vert),
                                    onPressed: () => widget.onPlaylistMenu!(
                                      anchorContext,
                                      playlist,
                                    ),
                                  ),
                                ),
                          onTap: () => widget.onSelectPlaylist(playlist),
                        );
                      }
                      if (kind == 'channel') {
                        final chUrl = '${item['url'] ?? ''}';
                        final chTitle = '${item['title'] ?? ''}';
                        final chAvatar = '${item['avatar'] ?? ''}';
                        return ListTile(
                          leading: VideoChannelAvatar(url: chAvatar, size: 42),
                          title: Text(chTitle),
                          subtitle:
                              (item['subtitle'] as String?)?.isNotEmpty == true
                              ? Text(item['subtitle'] as String)
                              : null,
                          onTap: chUrl.startsWith('/channel/')
                              ? () => widget.onSelectChannel(
                                  chUrl,
                                  chTitle,
                                  chAvatar,
                                )
                              : null,
                        );
                      }
                      final track = section.trackAt(index);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: VideoFeedCard(
                          track: track,
                          channelAvatar: track.channelAvatar ?? _avatar,
                          line1: track.videoLine1,
                          line2: track.videoLine2,
                          onTap: () => widget.onSelectVideo(track),
                          trailing: widget.onVideoMenu == null
                              ? null
                              : Builder(
                                  builder: (anchorContext) => Tooltip(
                                    message: '더보기',
                                    child: InkWell(
                                      key: Key('track-more-${track.id}'),
                                      customBorder: const CircleBorder(),
                                      onTap: () => widget.onVideoMenu!(
                                        anchorContext,
                                        track,
                                        section.videoTracks,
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
                                  ),
                                ),
                        ),
                      );
                    }, childCount: section.items.length),
                  ),
              ],
            if (loadingMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            SliverToBoxAdapter(child: SizedBox(height: widget.bottomPadding)),
          ],
        ),
      ),
    );
  }

  Widget _buildShortsGridSliver(BuildContext context, _ChannelSection section) {
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width >= 720
        ? 5
        : width >= 520
        ? 4
        : 3;
    final tracks = section.videoTracks;
    return SliverGrid(
      key: const Key('channel-shorts-grid'),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 2,
        mainAxisSpacing: 2,
        childAspectRatio: 9 / 16,
      ),
      delegate: SliverChildBuilderDelegate((context, index) {
        final track = tracks[index];
        final viewsText =
            (track.videoLine1?.trim().isNotEmpty == true
                    ? track.videoLine1!
                    : track.videoLine2 ?? '')
                .trim();
        return Material(
          key: ValueKey('channel-short-tile-${track.id}'),
          color: Colors.black,
          child: InkWell(
            onTap: () => widget.onSelectVideo(track),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (track.thumbnail.isNotEmpty)
                  VideoNetworkImage(
                    track.thumbnail,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        ColoredBox(color: track.coverColor),
                  )
                else
                  ColoredBox(color: track.coverColor),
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
                        colors: [Color(0x88000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 52,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Color(0xB8000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                ),
                if (widget.onVideoMenu != null)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Builder(
                      builder: (anchorContext) => Tooltip(
                        message: '더보기',
                        child: InkWell(
                          key: ValueKey('channel-short-more-${track.id}'),
                          customBorder: const CircleBorder(),
                          onTap: () =>
                              widget.onVideoMenu!(anchorContext, track, tracks),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(
                              Icons.more_horiz_rounded,
                              size: 18,
                              color: Colors.white,
                              shadows: [
                                Shadow(color: Color(0x80000000), blurRadius: 4),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (viewsText.isNotEmpty)
                  Positioned(
                    left: 8,
                    right: 8,
                    bottom: 8,
                    child: Text(
                      viewsText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: ReplicaFontSize.meta,
                        fontWeight: FontWeight.w600,
                        shadows: [
                          Shadow(color: Color(0x99000000), blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }, childCount: tracks.length),
    );
  }

  Widget _buildHeader(ThemeData theme, bool isDark) {
    final muted = theme.colorScheme.onSurfaceVariant;
    final hasBanner = _banner != null && _banner!.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasBanner) ...[
            ClipRRect(
              key: const Key('channel-banner'),
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 6,
                child: VideoNetworkImage(
                  _banner!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              VideoChannelAvatar(url: _avatar, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title ?? '',
                      key: const Key('channel-page-title'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: ReplicaFontSize.displayTitle,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    if (_line1 != null && _line1!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        _line1!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: ReplicaFontSize.meta,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                    if (_line2 != null && _line2!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        _line2!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: ReplicaFontSize.meta,
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (_description != null && _description!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                key: const Key('channel-description-more'),
                borderRadius: BorderRadius.circular(8),
                onTap: _openAboutDialog,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _description!.replaceAll('\n', ' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: ReplicaFontSize.meta,
                            color: muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '더보기',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: ReplicaFontSize.meta,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (_linksSummary != null && _linksSummary!.isNotEmpty) ...[
            const SizedBox(height: 6),
            InkWell(
              key: const Key('channel-links-summary'),
              borderRadius: BorderRadius.circular(8),
              onTap: _openAboutDialog,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(
                      Icons.link_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurface,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _linksSummary!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: ReplicaFontSize.meta,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_channelId != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: FilledButton(
                key: const Key('channel-page-subscribe'),
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: _subscribed == true
                      ? theme.colorScheme.surfaceContainerHigh
                      : (isDark ? replicaAccentColor : Colors.black),
                  foregroundColor: _subscribed == true
                      ? theme.colorScheme.onSurface
                      : Colors.white,
                ),
                onPressed: _subscribed == null || _updatingSubscription
                    ? null
                    : _toggleSubscribe,
                child: Text(
                  _subscribed == true ? '구독중' : '구독',
                  style: const TextStyle(
                    fontSize: ReplicaFontSize.action,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTabs(ThemeData theme) => Column(
    children: [
      SizedBox(
        height: 52,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: _tabs.length,
          separatorBuilder: (_, _) => const SizedBox(width: 18),
          itemBuilder: (context, index) {
            final tab = _tabs[index];
            final selected =
                tab.url == _activeTabUrl ||
                (_activeTabUrl == null && tab.selected);
            return InkWell(
              key: ValueKey('channel-tab-$index'),
              onTap: tab.url == null || selected
                  ? null
                  : () => _goToTab(tab.url!),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: selected
                          ? theme.colorScheme.onSurface
                          : Colors.transparent,
                      width: 2.2,
                    ),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  tab.title,
                  style: TextStyle(
                    fontSize: ReplicaFontSize.body,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? theme.colorScheme.onSurface
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          },
        ),
      ),
      Divider(
        height: 1,
        thickness: 0.5,
        color: theme.colorScheme.outlineVariant,
      ),
    ],
  );

  Widget _buildChips(ThemeData theme, List<_ChannelChip> chips, String url) =>
      SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          itemCount: chips.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final chip = chips[index];
            return ChoiceChip(
              key: ValueKey('channel-chip-$index'),
              label: Text(chip.title),
              selected: chip.selected,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: BorderSide.none,
              selectedColor: theme.colorScheme.onSurface,
              backgroundColor: theme.colorScheme.surfaceContainer,
              labelStyle: TextStyle(
                fontSize: 12.5,
                color: chip.selected
                    ? theme.colorScheme.surface
                    : theme.colorScheme.onSurface,
              ),
              onSelected: chip.token == null || chip.selected
                  ? null
                  : (_) => unawaited(
                      _loadPage(url: url, continuation: chip.token),
                    ),
            );
          },
        ),
      );

  Widget _buildPostCard(ThemeData theme, _ChannelPost post) {
    final muted = theme.colorScheme.onSurfaceVariant;
    final expanded = _expandedPostIds.contains(post.id);
    final longText = post.text.length > 140 || post.text.split('\n').length > 4;
    return Column(
      key: ValueKey('channel-post-${post.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  VideoChannelAvatar(url: post.avatar, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: ReplicaFontSize.body,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (post.published.isNotEmpty)
                          Text(
                            post.published,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: ReplicaFontSize.meta,
                              color: muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (post.text.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  post.text,
                  maxLines: expanded ? null : 4,
                  overflow: expanded ? null : TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: ReplicaFontSize.body,
                    height: 1.4,
                  ),
                ),
                if (longText)
                  GestureDetector(
                    onTap: () => setState(() {
                      if (expanded) {
                        _expandedPostIds.remove(post.id);
                      } else {
                        _expandedPostIds.add(post.id);
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        expanded ? '간략히' : '...자세히 알아보기',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        if (post.images.isNotEmpty)
          ChannelPostImages(
            key: PageStorageKey('post-images-${post.id}'),
            images: post.images,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Column(
            children: [
              if (post.likes.isNotEmpty || post.commentsCount.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (post.likes.isNotEmpty) ...[
                      Icon(Icons.thumb_up_outlined, size: 16, color: muted),
                      const SizedBox(width: 4),
                      Text(
                        post.likes,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(width: 16),
                    ],
                    if (post.commentsCount.isNotEmpty) ...[
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 16,
                        color: muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        post.commentsCount,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
        Divider(
          height: 1,
          thickness: 0.5,
          color: theme.colorScheme.outlineVariant,
        ),
      ],
    );
  }
}

class _ChannelAboutDialog extends StatefulWidget {
  const _ChannelAboutDialog({
    required this.core,
    required this.channelId,
    required this.title,
    required this.fallbackDescription,
    required this.aboutToken,
    required this.webSession,
    required this.onOpenUrl,
  });

  final ReplicaMusicCoreBridge core;
  final String channelId;
  final String title;
  final String? fallbackDescription;
  final String? aboutToken;
  final Map<String, dynamic>? webSession;
  final ValueChanged<String>? onOpenUrl;

  @override
  State<_ChannelAboutDialog> createState() => _ChannelAboutDialogState();
}

class _ChannelAboutDialogState extends State<_ChannelAboutDialog> {
  bool _loading = true;
  String _description = '';
  List<({String title, String displayUrl, String url})> _links = const [];
  String? _joined;
  String? _views;
  String? _country;

  @override
  void initState() {
    super.initState();
    _description = widget.fallbackDescription ?? '';
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final data = await widget.core.invoke({
        'op': 'channel_about',
        'channel_id': widget.channelId,
        if (widget.aboutToken != null) 'about_token': widget.aboutToken,
        if (widget.webSession != null) 'session': widget.webSession,
      });
      if (!mounted) return;
      final desc = (data['description'] as String?) ?? '';
      final parsedLinks = (data['links'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (l) => (
              title: '${l['title'] ?? ''}',
              displayUrl: '${l['display_url'] ?? ''}',
              url: '${l['url'] ?? ''}',
            ),
          )
          .where((l) => l.url.isNotEmpty)
          .toList(growable: false);
      setState(() {
        if (desc.isNotEmpty) _description = desc;
        _links = parsedLinks;
        _joined = data['joined'] as String?;
        _views = data['views'] as String?;
        _country = data['country'] as String?;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ReplicaWindowCard(
      maxHeightFactor: 0.72,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: ReplicaFontSize.sheetTitle,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '닫기',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 0.5),
          Flexible(
            child: ListView(
              key: const Key('channel-about-dialog'),
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              children: [
                if (_loading && _description.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_description.isNotEmpty) ...[
                  Text(
                    '설명',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    _description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: ReplicaFontSize.bodyCompact,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_links.isNotEmpty) ...[
                  Text(
                    '링크',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final link in _links)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.link_rounded),
                      title: Text(
                        link.title,
                        style: const TextStyle(
                          fontSize: ReplicaFontSize.bodyCompact,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        link.displayUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF065FD4),
                        ),
                      ),
                      onTap: () => widget.onOpenUrl?.call(link.url),
                    ),
                  const SizedBox(height: 12),
                ],
                if (_joined != null || _views != null || _country != null) ...[
                  Text(
                    '추가 정보',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_joined != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: muted,
                          ),
                          const SizedBox(width: 10),
                          Text(_joined!, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  if (_views != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.trending_up_rounded,
                            size: 18,
                            color: muted,
                          ),
                          const SizedBox(width: 10),
                          Text(_views!, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  if (_country != null)
                    Row(
                      children: [
                        Icon(Icons.public_rounded, size: 18, color: muted),
                        const SizedBox(width: 10),
                        Text(_country!, style: theme.textTheme.bodySmall),
                      ],
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

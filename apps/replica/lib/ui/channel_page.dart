import 'dart:async';

import 'package:flutter/material.dart';

import '../core/replica_music_core.dart';
import '../models/account_playlist.dart';
import '../models/library_models.dart';
import 'account_playlist_card.dart';
import 'video_feed_card.dart';

typedef _ChannelTab = ({String title, String? url, bool home, bool selected});
typedef _ChannelChip = ({String title, String? token, bool selected});
typedef _ChannelSection = ({
  String? title,
  String layout,
  List<Map<String, dynamic>> items,
});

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
    required this.onSelectPlaylist,
    required this.onSelectChannel,
  });

  final ReplicaMusicCoreBridge core;
  final String url;
  final String initialTitle;
  final String? initialAvatar;
  final Map<String, dynamic>? webSession;
  final double bottomPadding;
  final VoidCallback onBack;
  final ValueChanged<TrackItem> onSelectVideo;
  final ValueChanged<AccountPlaylist> onSelectPlaylist;
  final void Function(String url, String title, String? avatar) onSelectChannel;

  @override
  State<ChannelPage> createState() => _ChannelPageState();
}

class _ChannelPageState extends State<ChannelPage> {
  final ScrollController _scroll = ScrollController();
  String? _title;
  String? _line1;
  String? _line2;
  String? _avatar;
  String? _banner;
  String? _channelId;
  bool? _subscribed;
  bool _updatingSubscription = false;

  List<_ChannelTab> _tabs = const [];
  String? _activeTabUrl;
  List<_ChannelChip> _chips = const [];
  List<_ChannelSection> _sections = const [];
  String? _continuation;
  final Set<String> _seenCursors = {};
  bool _loading = true;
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
    _scroll.addListener(_maybeLoadMore);
    unawaited(_loadPage(url: widget.url, resetHeader: true));
  }

  @override
  void didUpdateWidget(ChannelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _title = widget.initialTitle;
      _avatar = widget.initialAvatar;
      _banner = null;
      _line1 = null;
      _line2 = null;
      _channelId = null;
      _subscribed = null;
      _tabs = const [];
      _activeTabUrl = widget.url;
      unawaited(_loadPage(url: widget.url, resetHeader: true));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    if (!_scroll.hasClients ||
        !_scroll.position.hasContentDimensions ||
        _scroll.position.extentAfter > 220 ||
        _loading ||
        _loadingMore ||
        _error != null ||
        _continuation == null) {
      return;
    }
    unawaited(_loadMore());
  }

  Future<void> _loadPage({
    required String url,
    String? continuation,
    bool resetHeader = false,
  }) async {
    final gen = ++_generation;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
      _emptyMessage = null;
      _activeTabUrl = url;
      _sections = const [];
      _continuation = null;
      _seenCursors.clear();
      if (resetHeader) {
        _chips = const [];
      }
    });
    try {
      final data = await widget.core.invoke({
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
        _error = '채널 정보를 불러오지 못했습니다.';
      });
    }
  }

  Future<void> _loadMore() async {
    final cursor = _continuation;
    final url = _activeTabUrl ?? widget.url;
    if (cursor == null || _loadingMore) return;
    final gen = _generation;
    setState(() => _loadingMore = true);
    try {
      final data = await widget.core.invoke({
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
          (s) => (
            title: s['title'] as String?,
            layout: '${s['layout'] ?? 'list'}',
            items: (s['items'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>()
                .toList(growable: false),
          ),
        )
        .where((s) => s.items.isNotEmpty)
        .toList(growable: false);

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
      if (tabsRaw.isNotEmpty) {
        _tabs = tabsRaw;
        final selectedTab = tabsRaw.where((t) => t.selected).firstOrNull;
        if (selectedTab?.url != null) _activeTabUrl = selectedTab!.url;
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
      _loading = false;
      _loadingMore = false;
    });
  }

  Future<void> _toggleSubscribe() async {
    final id = _channelId;
    final current = _subscribed;
    if (id == null || current == null || _updatingSubscription) return;
    setState(() => _updatingSubscription = true);
    try {
      await widget.core.invoke({
        'op': 'subscribe_video_channel',
        'channel_id': id,
        'subscribe': !current,
        if (widget.webSession != null) 'session': widget.webSession,
      });
      if (mounted) {
        setState(() => _subscribed = !current);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _updatingSubscription = false);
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
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('channel-page-back'),
                      tooltip: '뒤로',
                      onPressed: widget.onBack,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _title ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(child: _buildHeader(theme, isDark)),
            if (_tabs.isNotEmpty) SliverToBoxAdapter(child: _buildTabs(theme)),
            if (_chips.isNotEmpty)
              SliverToBoxAdapter(child: _buildChips(theme)),
            if (_loading)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (_error != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: TextButton(
                      onPressed: () => unawaited(
                        _loadPage(url: _activeTabUrl ?? widget.url),
                      ),
                      child: Text('$_error 다시 시도'),
                    ),
                  ),
                ),
              )
            else if (_sections.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _emptyMessage ?? '표시할 콘텐츠가 없습니다.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              for (final section in _sections) ...[
                if (section.title?.isNotEmpty == true)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                      child: Text(
                        section.title!,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final item = section.items[index];
                    final kind = item['kind'] as String? ?? 'video';
                    if (kind == 'playlist') {
                      final playlist = AccountPlaylist(
                        id: '${item['id'] ?? ''}',
                        title: '${item['title'] ?? ''}',
                        url: '${item['url'] ?? ''}',
                        subtitle: '${item['subtitle'] ?? ''}',
                        thumbnail: '${item['thumbnail'] ?? ''}',
                        itemCount: '${item['item_count'] ?? ''}',
                      );
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        child: AccountPlaylistCard(
                          playlist: playlist,
                          title: playlist.title,
                          radius: VideoAppearance.radiusOf(context),
                          trailing: const SizedBox.shrink(),
                          onTap: () => widget.onSelectPlaylist(playlist),
                        ),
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
                    final track = TrackItem.fromCoreJson(item);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: VideoFeedCard(
                        track: track,
                        channelAvatar: track.channelAvatar ?? _avatar,
                        line1: track.videoLine1,
                        line2: track.videoLine2,
                        onTap: () => widget.onSelectVideo(track),
                      ),
                    );
                  }, childCount: section.items.length),
                ),
              ],
            if (_loadingMore)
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

  Widget _buildHeader(ThemeData theme, bool isDark) {
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_banner != null && _banner!.isNotEmpty) ...[
            ClipRRect(
              key: const Key('channel-banner'),
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 4.2,
                child: Image.network(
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
              VideoChannelAvatar(url: _avatar, size: 68),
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
                        fontSize: 20,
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
                          fontSize: 13,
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
                          fontSize: 12.5,
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (_channelId != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: FilledButton(
                key: const Key('channel-page-subscribe'),
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: _subscribed == true
                      ? theme.colorScheme.surfaceContainerHigh
                      : (isDark ? Colors.white : Colors.black),
                  foregroundColor: _subscribed == true
                      ? theme.colorScheme.onSurface
                      : (isDark ? Colors.black : Colors.white),
                ),
                onPressed: _subscribed == null || _updatingSubscription
                    ? null
                    : _toggleSubscribe,
                child: Text(
                  _subscribed == true ? '구독중' : '구독',
                  style: const TextStyle(
                    fontSize: 13.5,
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
        height: 42,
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
                  : () => unawaited(_loadPage(url: tab.url!)),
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
                    fontSize: 14,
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

  Widget _buildChips(ThemeData theme) => SizedBox(
    height: 44,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      itemCount: _chips.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final chip = _chips[index];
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
                  _loadPage(
                    url: _activeTabUrl ?? widget.url,
                    continuation: chip.token,
                  ),
                ),
        );
      },
    ),
  );
}

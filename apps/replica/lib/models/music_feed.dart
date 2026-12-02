import 'library_models.dart';

class MusicFeedSection {
  const MusicFeedSection({required this.title, required this.entries});

  final String title;
  final List<MusicFeedEntry> entries;

  factory MusicFeedSection.fromJson(Map<String, dynamic> json) =>
      MusicFeedSection(
        title: json['title'] as String? ?? '',
        entries: [
          for (final item
              in (json['items'] as List<dynamic>? ?? const [])
                  .whereType<Map<String, dynamic>>())
            if (item['kind'] == 'video' && item['video_id'] is String)
              MusicFeedSong(TrackItem.fromCoreJson(item))
            else if (item['kind'] == 'playlist' && item['url'] is String)
              MusicFeedPlaylist(
                id: item['id'] as String? ?? '',
                title: item['title'] as String? ?? '',
                url: item['url'] as String,
                thumbnail: item['thumbnail'] as String? ?? '',
                subtitle: item['subtitle'] as String? ?? '',
                itemCount: item['item_count'] as String? ?? '',
              ),
        ],
      );
}

sealed class MusicFeedEntry {
  const MusicFeedEntry();
}

class MusicFeedSong extends MusicFeedEntry {
  const MusicFeedSong(this.track);

  final TrackItem track;
}

class MusicFeedPlaylist extends MusicFeedEntry {
  const MusicFeedPlaylist({
    required this.id,
    required this.title,
    required this.url,
    this.thumbnail = '',
    this.subtitle = '',
    this.itemCount = '',
  });

  final String id;
  final String title;
  final String url;
  final String thumbnail;
  final String subtitle;
  final String itemCount;
}

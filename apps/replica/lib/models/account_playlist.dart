class AccountPlaylist {
  const AccountPlaylist({
    required this.id,
    required this.title,
    required this.url,
    this.subtitle = '',
    this.thumbnail = '',
    this.itemCount = '',
  });

  final String id;
  final String title;
  final String url;
  final String subtitle;
  final String thumbnail;
  final String itemCount;

  factory AccountPlaylist.fromJson(Map<String, dynamic> json) =>
      AccountPlaylist(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        url: json['url'] as String? ?? '',
        subtitle: json['subtitle'] as String? ?? '',
        thumbnail: json['thumbnail'] as String? ?? '',
        itemCount: json['item_count'] as String? ?? '',
      );
}

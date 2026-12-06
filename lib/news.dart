/// One news story from ESPN's news feed.
class NewsItem {
  final String id;
  final String headline;
  final String description;
  final String? image;
  final String link;
  final DateTime? published;

  const NewsItem({
    required this.id,
    required this.headline,
    required this.description,
    required this.image,
    required this.link,
    required this.published,
  });

  /// Builds a story from one ESPN article. Returns null when it has no
  /// headline or no page to open.
  static NewsItem? fromEspn(Map<String, dynamic> a) {
    final headline = '${a['headline'] ?? a['title'] ?? ''}'.trim();
    if (headline.isEmpty) return null;

    String link = '';
    final links = a['links'];
    if (links is Map) {
      for (final key in const ['web', 'mobile']) {
        final l = links[key];
        if (l is Map && '${l['href'] ?? ''}'.isNotEmpty) {
          link = '${l['href']}';
          break;
        }
      }
    }
    if (link.startsWith('http://')) link = link.replaceFirst('http://', 'https://');
    if (!link.startsWith('https://')) return null;

    String? image;
    final images = a['images'];
    if (images is List) {
      for (final i in images) {
        if (i is Map && '${i['url'] ?? ''}'.isNotEmpty) {
          image = '${i['url']}'.replaceFirst('http://', 'https://');
          break;
        }
      }
    }

    return NewsItem(
      id: '${a['id'] ?? a['dataSourceIdentifier'] ?? link}',
      headline: headline,
      description: '${a['description'] ?? ''}'.trim(),
      image: image,
      link: link,
      published: DateTime.tryParse('${a['published'] ?? a['lastModified'] ?? ''}')
          ?.toLocal(),
    );
  }

  /// All stories in an ESPN news answer, newest first, without repeats.
  static List<NewsItem> parseList(Map<String, dynamic>? json) {
    final out = <NewsItem>[];
    final seen = <String>{};
    for (final a in (json?['articles'] as List?) ?? const []) {
      if (a is! Map<String, dynamic>) continue;
      final item = fromEspn(a);
      if (item == null || !seen.add(item.id)) continue;
      out.add(item);
    }
    out.sort((x, y) {
      final a = x.published, b = y.published;
      if (a == null && b == null) return 0;
      if (a == null) return 1;
      if (b == null) return -1;
      return b.compareTo(a);
    });
    return out;
  }
}

/// "5m ago", "3h ago", "2d ago", or a short date for older stories.
String timeAgo(DateTime? t, {DateTime? now}) {
  if (t == null) return '';
  final diff = (now ?? DateTime.now()).difference(t);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${t.day} ${m[t.month - 1]}';
}

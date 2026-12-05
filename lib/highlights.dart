/// One playable clip of a highlight (the player page address).
class HighlightVideo {
  final String title;
  final String src;
  const HighlightVideo(this.title, this.src);
}

/// One highlight entry from the grabit-feed JSON.
class Highlight {
  final String id;
  final String title;
  final String competition; // e.g. "ENGLAND: Championship"
  final String thumbnail;
  final String url;
  final DateTime date;
  final int clips;

  /// Clips with a player address. Empty if the feed gave none.
  final List<HighlightVideo> videos;

  const Highlight({
    required this.id,
    required this.title,
    required this.competition,
    required this.thumbnail,
    required this.url,
    required this.date,
    required this.clips,
    this.videos = const [],
  });

  static Highlight? fromJson(Map<String, dynamic> j) {
    final url = '${j['url'] ?? ''}';
    final title = '${j['title'] ?? ''}';
    if (url.isEmpty || title.isEmpty) return null;
    final videos = j['videos'];
    final playable = <HighlightVideo>[];
    if (videos is List) {
      final re = RegExp(r'''src=['"]([^'"]+)['"]''');
      for (final v in videos) {
        if (v is! Map) continue;
        final m = re.firstMatch('${v['embed'] ?? ''}');
        if (m == null) continue;
        final title = '${v['title'] ?? ''}'.trim();
        playable.add(HighlightVideo(
          title.isEmpty ? 'Highlights' : title,
          m.group(1)!.replaceAll('&amp;', '&'),
        ));
      }
    }
    return Highlight(
      id: '${j['id'] ?? url}',
      title: title,
      competition: '${j['competition'] ?? ''}',
      thumbnail: '${j['thumbnail'] ?? ''}',
      url: url,
      date: DateTime.tryParse('${j['date']}')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      clips: videos is List && videos.isNotEmpty ? videos.length : 1,
      videos: playable,
    );
  }

  /// Competition name without country or stage: "Champions League".
  String get label {
    var s = competition;
    final i = s.indexOf(':');
    if (i >= 0) s = s.substring(i + 1);
    final c = s.indexOf(',');
    if (c >= 0) s = s.substring(0, c);
    s = s.trim();
    return s.isEmpty ? competition : s;
  }

  /// Country (or region) part, title-cased: "England".
  String get country {
    final i = competition.indexOf(':');
    if (i <= 0) return '';
    final raw = competition.substring(0, i).trim().toLowerCase();
    return raw
        .split(' ')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  /// Same competition in two countries must not share a filter.
  String get key => '$country|$label';

  /// "2 hours ago", "3 days ago".
  String ago([DateTime? now]) {
    final diff = (now ?? DateTime.now()).difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return h == 1 ? '1 hour ago' : '$h hours ago';
    }
    final d = diff.inDays;
    return d == 1 ? '1 day ago' : '$d days ago';
  }
}

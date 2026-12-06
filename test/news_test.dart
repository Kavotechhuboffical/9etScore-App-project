import 'package:flutter_test/flutter_test.dart';
import 'package:fulltime/news.dart';

void main() {
  test('parses ESPN articles and skips unusable ones', () {
    final list = NewsItem.parseList({
      'articles': [
        {
          'id': 1,
          'headline': 'Older story',
          'description': 'Text',
          'published': '2026-12-05T10:00:00Z',
          'images': [
            {'url': 'http://a.espncdn.com/x.jpg'}
          ],
          'links': {
            'web': {'href': 'https://www.espn.com/soccer/story/_/id/1'}
          },
        },
        {
          'id': 2,
          'headline': 'Newer story',
          'published': '2026-12-06T10:00:00Z',
          'links': {
            'web': {'href': 'https://www.espn.com/soccer/story/_/id/2'}
          },
        },
        {'id': 3, 'headline': 'No link'},
        {'id': 4, 'links': {}},
      ],
    });
    expect(list.length, 2);
    expect(list.first.headline, 'Newer story');
    expect(list.last.image, 'https://a.espncdn.com/x.jpg');
  });

  test('timeAgo', () {
    final now = DateTime(2026, 12, 6, 12);
    expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), '5m ago');
    expect(timeAgo(now.subtract(const Duration(hours: 3)), now: now), '3h ago');
    expect(timeAgo(null), '');
  });
}

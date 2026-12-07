import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/highlights.dart';

void main() {
  test('reads a highlight entry', () {
    final h = Highlight.fromJson({
      'id': 'x',
      'title': 'Maritimo - Nacional',
      'competition': 'EUROPE: Champions League, League Stage',
      'thumbnail': 'https://example.com/t.jpeg',
      'url': 'https://example.com/v',
      'date': '2026-11-27T20:15:00+00:00',
      'videos': [
        {
          'title': 'Highlights',
          'embed':
              "<iframe src='https://example.com/embed/v/abc/?token=t&utm_source=api'></iframe>",
        },
        {'title': 'Goal'},
      ],
    });
    expect(h, isNotNull);
    expect(h!.label, 'Champions League');
    expect(h.country, 'Europe');
    expect(h.clips, 2);
    expect(h.videos.length, 1);
    expect(h.videos.first.src,
        'https://example.com/embed/v/abc/?token=t&utm_source=api');
  });

  test('skips an entry without a link', () {
    expect(Highlight.fromJson({'title': 'A - B'}), isNull);
  });
}

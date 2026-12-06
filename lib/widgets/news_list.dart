import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../news.dart';
import '../screens/article_screen.dart';
import '../theme.dart';

/// News stories: the first one big with its picture, the rest as rows.
class NewsList extends StatelessWidget {
  final List<NewsItem> items;
  const NewsList(this.items, {super.key});

  void _open(BuildContext context, NewsItem n) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ArticleScreen(n)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final n = items[i];
        return i == 0 && n.image != null
            ? _lead(context, n)
            : _row(context, n);
      },
    );
  }

  Widget _pic(String url, {double? width, double? height}) {
    return CachedNetworkImage(
      imageUrl: url,
      width: width,
      height: height,
      fit: BoxFit.cover,
      fadeInDuration: Duration.zero,
      placeholder: (_, __) => Container(color: C.adBg),
      errorWidget: (_, __, ___) => Container(
        color: C.adBg,
        alignment: Alignment.center,
        child: Icon(Icons.image_outlined, color: C.muted),
      ),
    );
  }

  Widget _lead(BuildContext context, NewsItem n) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: InkWell(
        onTap: () => _open(context, n),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: C.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _pic(n.image!, width: double.infinity),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n.headline,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 17,
                            height: 1.25,
                            fontWeight: FontWeight.w800,
                            color: C.ink)),
                    if (n.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(n.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, color: C.muted)),
                    ],
                    const SizedBox(height: 10),
                    Text(timeAgo(n.published),
                        style: TextStyle(fontSize: 12, color: C.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, NewsItem n) {
    return InkWell(
      onTap: () => _open(context, n),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.headline,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: C.ink)),
                  const SizedBox(height: 8),
                  Text(timeAgo(n.published),
                      style: TextStyle(fontSize: 12, color: C.muted)),
                ],
              ),
            ),
            if (n.image != null) ...[
              const SizedBox(width: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _pic(n.image!, width: 92, height: 70),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

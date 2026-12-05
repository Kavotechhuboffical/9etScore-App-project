import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../highlights.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';
import 'highlight_player_screen.dart';

/// Vertical pager of highlight clips, one per page. The first page also has a
/// big banner ad slot (placeholder until an ad network is added).
class HighlightsScreen extends StatefulWidget {
  const HighlightsScreen({super.key});

  @override
  State<HighlightsScreen> createState() => _HighlightsScreenState();
}

class _HighlightsScreenState extends State<HighlightsScreen> {
  final PageController _pager = PageController();
  List<Highlight> _all = [];
  bool _loading = true;
  String? _error;
  String? _filter; // Highlight.key, null = all
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _load({bool force = false}) async {
    var quiet = false;
    if (_all.isEmpty) {
      final saved = await api.cachedHighlights();
      if (!mounted) return;
      if (saved != null && saved.isNotEmpty) {
        setState(() {
          _all = saved;
          _loading = false;
          _error = null;
        });
        quiet = true;
      }
    }
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final list = await api.highlights(force: force);
      if (!mounted) return;
      setState(() {
        _all = list;
        _loading = false;
        _error = null;
        // Keep the person's place unless the list changed under them.
        if (_filter != null && !list.any((h) => h.key == _filter)) _filter = null;
        if (_page >= _shown.length) _page = 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_all.isEmpty) _error = '$e';
      });
    }
  }

  List<Highlight> get _shown =>
      _filter == null ? _all : _all.where((h) => h.key == _filter).toList();

  /// Most common competitions first, at most 8 chips.
  List<MapEntry<String, String>> get _chips {
    final counts = <String, int>{};
    final sample = <String, Highlight>{};
    for (final h in _all) {
      counts[h.key] = (counts[h.key] ?? 0) + 1;
      sample.putIfAbsent(h.key, () => h);
    }
    final keys = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final top = keys.take(8).toList();
    final labelCount = <String, int>{};
    for (final k in top) {
      final l = sample[k]!.label;
      labelCount[l] = (labelCount[l] ?? 0) + 1;
    }
    return [
      for (final k in top)
        MapEntry(
          k,
          labelCount[sample[k]!.label]! > 1 && sample[k]!.country.isNotEmpty
              ? '${sample[k]!.label} (${sample[k]!.country})'
              : sample[k]!.label,
        ),
    ];
  }

  void _setFilter(String? key) {
    setState(() {
      _filter = key;
      _page = 0;
    });
    if (_pager.hasClients) _pager.jumpToPage(0);
  }

  void _open(Highlight h) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => HighlightPlayerScreen(h)),
    );
  }

  void _go(int delta, int count) {
    final target = _page + delta;
    if (target < 0 || target >= count) return;
    _pager.animateToPage(target,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Highlights',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: C.ink)),
          ),
        ),
        if (_all.isNotEmpty) _chipRow(),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _chipRow() {
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        children: [
          _chip('All', _filter == null, () => _setFilter(null)),
          for (final c in _chips)
            _chip(c.value, _filter == c.key, () => _setFilter(c.key)),
        ],
      ),
    );
  }

  Widget _chip(String label, bool on, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? C.primary : C.border),
          ),
          child: Text(label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: on ? C.primary : C.ink,
              )),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const HighlightsSkeleton();
    if (_error != null) {
      return ErrorView(_error!, onRetry: () => _load(force: true));
    }
    final list = _shown;
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text('No highlights yet. Check back soon.',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
        ),
      );
    }
    final page = _page.clamp(0, list.length - 1).toInt();
    return Stack(
      children: [
        PageView.builder(
          controller: _pager,
          scrollDirection: Axis.vertical,
          itemCount: list.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (context, i) => _HighlightPage(
            item: list[i],
            showAd: i == 0,
            onOpen: () => _open(list[i]),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 16,
          child: Container(
            width: 48,
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: C.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: C.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    tooltip: 'Previous highlight',
                    padding: EdgeInsets.zero,
                    onPressed: page > 0 ? () => _go(-1, list.length) : null,
                    icon: const Icon(Icons.keyboard_arrow_up),
                    color: C.ink,
                    disabledColor: C.switchOff,
                  ),
                ),
                Text('${page + 1}/${list.length}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: C.muted)),
                SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    tooltip: 'Next highlight',
                    padding: EdgeInsets.zero,
                    onPressed:
                        page < list.length - 1 ? () => _go(1, list.length) : null,
                    icon: const Icon(Icons.keyboard_arrow_down),
                    color: C.primary,
                    disabledColor: C.switchOff,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HighlightPage extends StatelessWidget {
  final Highlight item;
  final bool showAd;
  final VoidCallback onOpen;
  const _HighlightPage(
      {required this.item, required this.showAd, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    // Never scrolls by itself, so swipes always change the page.
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(color: C.adBg),
                        if (item.thumbnail.isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: item.thumbnail,
                            fit: BoxFit.cover,
                            fadeInDuration: const Duration(milliseconds: 150),
                            errorWidget: (_, __, ___) => const SizedBox(),
                          ),
                        Container(color: Colors.black.withValues(alpha: 0.18)),
                        Center(
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: const BoxDecoration(
                              color: Color(0xB8101820),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.play_arrow_rounded,
                                color: Colors.white, size: 36),
                          ),
                        ),
                        Positioned(
                          left: 12,
                          top: 12,
                          child: _badge(item.label),
                        ),
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: _badge(
                              item.clips > 1 ? '${item.clips} clips' : 'Highlights'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: C.ink)),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (item.country.isNotEmpty) item.country,
                          item.ago(),
                        ].join(' · '),
                        style: TextStyle(fontSize: 13, color: C.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (showAd) ...[
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text('ADVERTISEMENT',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.9,
                      color: C.muted)),
            ),
            const SizedBox(height: 8),
            Container(
              height: 250,
              width: double.infinity,
              decoration: BoxDecoration(
                color: C.adBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: C.adBorder, width: 1.5),
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Big banner ad',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: C.ink)),
                  const SizedBox(height: 6),
                  Text('Medium rectangle, 300 x 250',
                      style: TextStyle(fontSize: 13, color: C.muted)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _badge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xCC101820),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(text,
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white)),
    );
  }
}

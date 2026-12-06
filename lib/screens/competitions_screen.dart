import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../services.dart';
import '../theme.dart';

class _Option {
  final String code;
  final String name;
  final String short;
  const _Option(this.code, this.name, this.short);
}

/// Pick the competitions shown in "My picks": search, select all, clear, save.
class CompetitionsScreen extends StatefulWidget {
  const CompetitionsScreen({super.key});

  @override
  State<CompetitionsScreen> createState() => _CompetitionsScreenState();
}

class _CompetitionsScreenState extends State<CompetitionsScreen> {
  final TextEditingController _search = TextEditingController();
  late final Set<String> _sel;
  late bool _mine = settings.picksOnly;
  List<_Option> _popular = [];
  List<_Option> _other = [];

  @override
  void initState() {
    super.initState();
    _sel = {...settings.picks};
    _build();
    _discover();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static String _initials(String name) {
    final words = name
        .replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) {
      final w = words.first.toUpperCase();
      return w.length > 4 ? w.substring(0, 4) : w;
    }
    final s = words.take(4).map((w) => w[0].toUpperCase()).join();
    return s;
  }

  /// Popular list first, then every other competition we have seen or picked.
  void _build() {
    final popularCodes = popularCompetitions.map((l) => l.code).toSet();
    final others = <String>{
      ...api.leagueNames.keys,
      ..._sel,
    }..removeWhere((c) => c.isEmpty || popularCodes.contains(c));
    final list = [
      for (final c in others)
        _Option(c, api.leagueName(c), _initials(api.leagueName(c))),
    ]..sort((a, b) => a.name.compareTo(b.name));
    _popular = [
      for (final l in popularCompetitions) _Option(l.code, l.name, l.shortName),
    ];
    _other = list;
  }

  /// Learn which other competitions have matches around today.
  Future<void> _discover() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final d in [today, today.add(const Duration(days: 1))]) {
      try {
        await api.fixturesByDate(d);
      } catch (_) {
        // The grid still works with the popular list.
      }
    }
    if (!mounted) return;
    setState(_build);
  }

  List<_Option> _filter(List<_Option> list) {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return list;
    return list
        .where((o) =>
            o.name.toLowerCase().contains(q) ||
            o.short.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _save() async {
    await settings.setPicks(_sel);
    // Saving picks means the person wants to see them.
    if (_sel.isNotEmpty) await settings.setPicksOnly(true);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final popular = _filter(_popular);
    final other = _filter(_other);
    final visible = [...popular, ...other];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back, color: C.ink),
                    ),
                    Text('Choose competitions',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: C.ink)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: _segment('All available', !_mine, () {
                        setState(() => _mine = false);
                        settings.setPicksOnly(false);
                      }),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _segment('My picks', _mine,
                          () => setState(() => _mine = true)),
                    ),
                  ],
                ),
              ),
              if (_mine) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: C.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search, size: 20, color: C.muted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _search,
                          style: TextStyle(fontSize: 14, color: C.ink),
                          cursorColor: C.primary,
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: 'Search for competitions',
                            hintStyle: TextStyle(color: C.muted, fontSize: 14),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      if (_search.text.isNotEmpty)
                        GestureDetector(
                          onTap: () => setState(_search.clear),
                          child: Icon(Icons.cancel, size: 18, color: C.muted),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${_sel.length} selected',
                        style: TextStyle(fontSize: 13, color: C.muted)),
                    Row(
                      children: [
                        _smallButton('Select all', () {
                          setState(() => _sel.addAll(visible.map((o) => o.code)));
                        }),
                        const SizedBox(width: 8),
                        _smallButton('Clear', () {
                          setState(() => _sel.clear());
                        }),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? Center(
                        child: Text('No competitions found',
                            style: TextStyle(
                                color: C.muted, fontWeight: FontWeight.w600)),
                      )
                    : CustomScrollView(
                        slivers: [
                          if (popular.isNotEmpty) ..._section(
                              'Popular competitions', popular),
                          if (other.isNotEmpty) ..._section(
                              'Other competitions', other),
                          const SliverToBoxAdapter(child: SizedBox(height: 12)),
                        ],
                      ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: C.border)),
                ),
                child: GestureDetector(
                  onTap: _save,
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: C.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text('Save picks',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: C.onPrimary)),
                  ),
                ),
              ),
              ] else
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                          'Showing every competition available. Tap My picks to choose only the ones you want.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 14, height: 1.4, color: C.muted)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _section(String title, List<_Option> items) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Text(title,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            mainAxisExtent: 112,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) => _tile(items[i]),
            childCount: items.length,
          ),
        ),
      ),
    ];
  }

  Widget _segment(String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? C.primary : C.border),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: on ? C.primary : C.ink,
            )),
      ),
    );
  }

  Widget _smallButton(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: C.border),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: C.ink)),
      ),
    );
  }

  Widget _tile(_Option o) {
    final on = _sel.contains(o.code);
    return GestureDetector(
      onTap: () => setState(() => on ? _sel.remove(o.code) : _sel.add(o.code)),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: on ? C.primarySoft : C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? C.primary : C.border),
        ),
        child: Stack(
          children: [
            Positioned(
              right: 0,
              top: 0,
              child: Icon(on ? Icons.star : Icons.star_border,
                  size: 18, color: on ? C.primary : C.muted),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: C.primaryTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(o.short,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(o.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                          color: C.ink)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

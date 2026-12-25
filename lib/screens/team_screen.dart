import '../widgets/haptic_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../team_data.dart';
import '../theme.dart';
import '../widgets/extras.dart';
import '../widgets/ad_banner.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';
import '../widgets/team_cover.dart';
import 'competition_screen.dart';
import 'squad_screen.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _date(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

String _ordinal(int n) {
  final r = n % 100;
  if (r >= 11 && r <= 13) return '${n}th';
  switch (n % 10) {
    case 1:
      return '${n}st';
    case 2:
      return '${n}nd';
    case 3:
      return '${n}rd';
    default:
      return '${n}th';
  }
}

/// Opens the team page. Does nothing when we do not know the competition
/// (the feed needs it), so a tap on such a crest is simply ignored.
void openTeam(BuildContext context, Team team, String leagueCode,
    {Object? heroTag}) {
  if (team.id.isEmpty || leagueCode.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute(
        builder: (_) => TeamScreen(team, leagueCode, heroTag: heroTag)),
  );
}

/// Team page: crest, league position, form (last five results) and recent
/// results. Only finished matches, never the one about to be played. Shows saved data first, then refreshes quietly.
class TeamScreen extends StatefulWidget {
  final Team team;
  final String leagueCode;
  /// Same tag as the crest and name the user tapped, so they glide here.
  final Object? heroTag;
  const TeamScreen(this.team, this.leagueCode, {super.key, this.heroTag});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 800))
    ..forward();
  Color? _tint;
  final ValueNotifier<double> _scrolled = ValueNotifier(0);
  String? _tintFor;

  @override
  void dispose() {
    _intro.dispose();
    _scrolled.dispose();
    super.dispose();
  }

  void _findTint(String? logo) {
    if (logo == null || logo == _tintFor) return;
    _tintFor = logo;
    badgeColour(logo).then((c) {
      if (mounted && c != null) setState(() => _tint = c);
    });
  }

  /// The club colour mixed softly into the page colour.
  Color get _top =>
      Color.alphaBlend((_tint ?? C.primary).withAlpha(C.dark ? 80 : 40), C.bg);

  TeamSchedule? _data;
  StandingRow? _row;
  bool _loading = true;
  bool _failed = false;

  String get _id => widget.team.id;
  /// The competition code the feeds understand. A match that is not played
  /// yet can arrive with a number code ("l700"); it is turned into "eng.1"
  /// before anything is loaded.
  late String _code = widget.leagueCode;

  @override
  void initState() {
    super.initState();
    _load();
    _loadPosition();
  }

  Future<void> _load({bool force = false, int attempt = 0}) async {
    if (_data == null) {
      final saved = await api.cachedTeamSchedule(_code, _id);
      if (!mounted) return;
      if (saved != null && saved.results.isNotEmpty) {
        setState(() => _data = saved);
      }
    }
    setState(() {
      _loading = _data == null;
      _failed = false;
    });
    try {
      final fresh = await api.teamSchedule(_code, _id, force: force);
      if (!mounted) return;
      setState(() {
        if (fresh != null && fresh.results.isNotEmpty) _data = fresh;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      // Nothing to show yet: try again by itself (once, 3 seconds later)
      // before showing the error. The skeleton stays on screen meanwhile.
      if (_data == null && attempt < 1) {
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!mounted) return;
        return _load(force: true, attempt: attempt + 1);
      }
      setState(() {
        _loading = false;
        _failed = _data == null;
      });
    }
  }

  /// League position is a nice extra: if the table is missing, it is left out.
  Future<void> _loadPosition() async {
    try {
      _code = await api.resolveLeagueSlug(_code);
      final rows = await api.cachedStandings(_code);
      if (mounted) _pickRow(rows);
      final fresh = await api.standingsByCode(_code);
      if (mounted) _pickRow(fresh);
    } catch (_) {}
  }

  void _pickRow(List<StandingRow>? rows) {
    if (rows == null) return;
    for (final r in rows) {
      if (r.team.id == _id) {
        setState(() => _row = r);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        // Small banner under the team page, same as the match page. It takes
        // no space until it loads and hides while the no-ads reward runs.
        bottomNavigationBar: Container(
          width: double.infinity,
          color: C.nav,
          child: const SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [AdBanner()],
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Stack(
            children: [
              // The page fills the whole screen, so the cover starts at the
              // very top, behind the status bar and the back button.
              Positioned.fill(
                child: NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n.metrics.axis == Axis.vertical) {
                      _scrolled.value = n.metrics.pixels;
                    }
                    return false;
                  },
                  child: _body(),
                ),
              ),
              // Clear at first; it gets colour once the page is scrolled.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ValueListenableBuilder<double>(
                  valueListenable: _scrolled,
                  builder: (context, px, _) => Container(
                    color: _top.withAlpha(((px / 60).clamp(0.0, 1.0) * 255).round()),
                    padding: EdgeInsets.only(
                        top: MediaQuery.paddingOf(context).top),
                    // The small badge comes in as the big one leaves.
                    child: _topBar(((px - 70) / 50).clamp(0.0, 1.0).toDouble()),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(double shown) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.arrow_back, color: C.ink),
          ),
          Expanded(child: _barTitle(shown)),
          ListenableBuilder(
            listenable: favorites,
            builder: (context, _) {
              final fav = favorites.isFavorite(_id);
              return IconButton(
                tooltip: fav ? 'Unfollow' : 'Follow',
                onPressed: () => favorites.toggle(widget.team),
                icon: BounceStar(on: fav, off: C.ink),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Small badge and name in the middle of the top bar. They rise and grow
  /// with the finger.
  Widget _barTitle(double t) {
    final name = widget.team.name.isNotEmpty
        ? widget.team.name
        : (_data?.name ?? '');
    return IgnorePointer(
      child: ExcludeSemantics(
        excluding: t == 0,
        child: Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.scale(
                  scale: 0.7 + 0.3 * t,
                  child: TeamLogo(widget.team.logo ?? _data?.logo, size: 30),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: C.ink)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final d = _data;
    if (d == null) {
      if (_loading) {
        return Column(
          children: [
            _header(null),
            const Expanded(child: MatchListSkeleton()),
          ],
        );
      }
      return Column(
        children: [
          _header(null),
          Expanded(
            child: _failed
                ? ErrorView(busyMessage, onRetry: () => _load(force: true))
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('No recent matches to show yet',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: C.muted)),
                    ),
                  ),
          ),
        ],
      );
    }
    return HapticRefresh(
      onRefresh: () => _load(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _header(d),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => SquadScreen(_code, widget.team))),
              icon: const Icon(Icons.groups_outlined),
              label: const Text('Squad'),
            ),
          ),
          if (d.results.isNotEmpty) ...[
            _band('Recent results'),
            for (final m in d.results.take(6))
              MatchTile(m,
                  key: ValueKey('tr-${m.id}'),
                  teamLinks: false,
                  caption: _date(m.kickoff)),
          ],
        ],
      ),
    );
  }

  Widget _glide(Object? tag, Widget child) =>
      tag == null ? child : Hero(tag: tag, child: child);

  Widget _header(TeamSchedule? d) {
    final name = widget.team.name.isNotEmpty
        ? widget.team.name
        : (d?.name ?? '');
    final logo = widget.team.logo ?? d?.logo;
    final letters = <String>[];
    if (d != null) {
      for (final m in d.results.take(5)) {
        final l = resultLetter(m, _id);
        if (l != null) letters.add(l);
      }
    }
    final r = _row;
    _findTint(logo);
    return TeamCover(
      top: _top,
      bottom: C.bg,
      dot: _tint ?? C.primary,
      logo: logo,
      intro: _intro,
      child: Padding(
      // Room for the status bar and the back button, which sit on top.
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.paddingOf(context).top + 60, 16, 12),
      child: Column(
        children: [
          _glide(widget.heroTag, TeamLogo(logo, size: 64)),
          const SizedBox(height: 10),
          _glide(
              widget.heroTag == null ? null : (widget.heroTag, 'name'),
              Material(
                type: MaterialType.transparency,
                child: Text(name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: C.ink)),
              )),
          const SizedBox(height: 2),
          GestureDetector(
            onTap: () => openCompetition(context, _code),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(api.leagueName(_code),
                  style: TextStyle(
                      fontSize: 13,
                      color: C.primary,
                      fontWeight: FontWeight.w600)),
            ),
          ),
          if (r != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: C.primaryTint,
              ),
              child: Text(
                '${_ordinal(r.rank)} · ${r.points} pts · ${r.played} played',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: C.primary),
              ),
            ),
          ],
          if (letters.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [for (final l in letters) _badge(l)],
            ),
          ],
        ],
      ),
      ),
    );
  }

  Widget _badge(String l) {
    final color = l == 'W'
        ? C.primary
        : (l == 'L' ? C.danger : C.muted);
    return Container(
      width: 26,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(l,
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }

  Widget _band(String text) {
    return Container(
      width: double.infinity,
      color: C.adBg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(text,
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: C.ink)),
    );
  }
}

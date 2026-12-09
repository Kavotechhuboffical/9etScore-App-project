import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart' show formatClock;
import '../theme.dart';
import '../tips.dart';
import '../widgets/ad_banner.dart';
import '../widgets/haptic_refresh.dart';
import '../widgets/match_tile.dart' show TeamLogo;

const _kFooter = 'Analysis from past results, not a promise. 18+ only.';
const _kTeal = Color(0xFF1BB3A6);
const _kGold = Color(0xFFC89A3A);
const _kNavy = Color(0xFF0D2D42);

Color get _green => C.dark ? const Color(0xFF3DD68C) : const Color(0xFF1F9D55);
Color get _red => C.dark ? const Color(0xFFFF6B6B) : const Color(0xFFD64545);
Color get _amber => C.dark ? const Color(0xFFE0A93B) : const Color(0xFFB7791F);

/// The round middle button of the bottom bar: teal fill, gold ring, navy target.
class TipsNavIcon extends StatelessWidget {
  final bool selected;
  const TipsNavIcon({super.key, this.selected = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _kTeal,
        border: Border.all(color: _kGold, width: selected ? 2.5 : 2),
      ),
      child: const Icon(Icons.gps_fixed, size: 18, color: _kNavy),
    );
  }
}

/// The Tips tab: Safe or Bold, a record card, then Today and Yesterday.
class TipsScreen extends StatefulWidget {
  const TipsScreen({super.key});

  @override
  State<TipsScreen> createState() => _TipsScreenState();
}

class _TipsScreenState extends State<TipsScreen> {
  bool _bold = false;

  @override
  void initState() {
    super.initState();
    tipsStore.addListener(_onStore);
    tipOpenRequest.addListener(_maybeOpen);
    tipsStore.load();
  }

  @override
  void dispose() {
    tipsStore.removeListener(_onStore);
    tipOpenRequest.removeListener(_maybeOpen);
    super.dispose();
  }

  void _onStore() {
    if (!mounted) return;
    setState(() {});
    _maybeOpen();
  }

  /// A tapped push asks for one tip's analysis. Wait until the list has it.
  void _maybeOpen() {
    final id = tipOpenRequest.value;
    if (id == null) return;
    final d = tipsStore.data;
    if (d == null) return;
    TipItem? found;
    for (final t in d.tips) {
      if (t.id == id) found = t;
    }
    if (found == null) {
      if (!tipsStore.loading) tipOpenRequest.value = null;
      return;
    }
    tipOpenRequest.value = null;
    final tip = found;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => TipAnalysisScreen(tip)));
    });
  }

  static String _prevDay(String day) {
    final d = DateTime.tryParse(day);
    if (d == null) return '';
    return DateTime.utc(d.year, d.month, d.day - 1)
        .toIso8601String()
        .substring(0, 10);
  }

  static String _dayLabel(String day, String today) {
    if (day == today) return 'Today';
    if (day == _prevDay(today)) return 'Yesterday';
    return day;
  }

  @override
  Widget build(BuildContext context) {
    final d = tipsStore.data;
    final tier = _bold ? 'bold' : 'safe';
    // The header (title, record pill, Safe or Bold) stays fixed. Only the
    // list below it scrolls.
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Text('Tips',
                  style: TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800, color: C.ink)),
              const Spacer(),
              if (d != null) _RecordPill(record: _bold ? d.bold : d.safe),
            ],
          ),
        ),
        _Segments(bold: _bold, onChanged: (v) => setState(() => _bold = v)),
        const SizedBox(height: 4),
      ],
    );
    final children = <Widget>[];

    if (d == null) {
      children.add(const SizedBox(height: 24));
      if (tipsStore.failed && !tipsStore.loading) {
        children.add(_Message(
            title: 'Tips could not load',
            line: 'Check your internet and pull down to try again.'));
      } else {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator()),
        ));
      }
    } else {
      if (_bold) {
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _amber.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 20, color: _amber),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Bold tips pay more but lose more often.',
                      style: TextStyle(fontSize: 13, color: C.ink)),
                ),
              ],
            ),
          ),
        ));
      }

      final byDay = <String, List<TipItem>>{};
      for (final t in d.tips.where((t) => t.tier == tier)) {
        byDay.putIfAbsent(t.day, () => []).add(t);
      }
      // Today always has a section, so an empty day says why.
      if (d.today.isNotEmpty) byDay.putIfAbsent(d.today, () => []);
      final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
      for (final day in days) {
        final list = byDay[day]!..sort((a, b) => a.kick.compareTo(b.kick));
        children.add(_GroupTitle(_dayLabel(day, d.today)));
        if (list.isEmpty) {
          children.add(_Message(
              title: d.published ? 'No strong tip today' : 'Tips come in the morning',
              line: d.published
                  ? 'We only show a tip when the numbers are strong enough.'
                  : 'Check back after the morning. Tips are made once a day.'));
        } else {
          for (final t in list) {
            children.add(_TipCard(
              tip: t,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => TipAnalysisScreen(t))),
            ));
          }
        }
      }
    }

    children.add(Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Text(_kFooter,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: C.muted)),
    ));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        Expanded(
          child: HapticRefresh(
            onRefresh: tipsStore.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: children,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- pieces

class _Segments extends StatelessWidget {
  final bool bold;
  final ValueChanged<bool> onChanged;
  const _Segments({required this.bold, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget seg(String text, bool selected, bool value) {
      return Expanded(
        child: GestureDetector(
          onTap: () {
            if (selected) return;
            HapticFeedback.selectionClick();
            onChanged(value);
          },
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? C.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(text,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: selected ? C.onPrimary : C.muted)),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.border),
        ),
        child: Row(
          children: [
            seg('Safe', !bold, false),
            seg('Bold', bold, true),
          ],
        ),
      ),
    );
  }
}

/// A thin record button for the header: the last 30 days, won and lost.
class _RecordPill extends StatelessWidget {
  final TipRecord record;
  const _RecordPill({required this.record});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: C.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('30 days',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: C.muted)),
          const SizedBox(width: 10),
          Icon(Icons.check, size: 14, color: _green),
          const SizedBox(width: 2),
          Text('${record.won}',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: _green)),
          const SizedBox(width: 10),
          Icon(Icons.close, size: 14, color: _red),
          const SizedBox(width: 2),
          Text('${record.lost}',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: _red)),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  final String text;
  const _GroupTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: C.ink)),
      );
}

class _Message extends StatelessWidget {
  final String title;
  final String line;
  const _Message({required this.title, required this.line});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.border),
          ),
          child: Column(
            children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
              const SizedBox(height: 4),
              Text(line,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: C.muted)),
            ],
          ),
        ),
      );
}

class _StatusPill extends StatelessWidget {
  final String status;
  const _StatusPill(this.status);

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final IconData icon;
    late final String text;
    switch (status) {
      case 'won':
        color = _green;
        icon = Icons.check;
        text = 'Won';
        break;
      case 'lost':
        color = _red;
        icon = Icons.close;
        text = 'Lost';
        break;
      case 'void':
        color = C.muted;
        icon = Icons.remove;
        text = 'Void';
        break;
      default:
        color = C.muted;
        icon = Icons.schedule;
        text = 'Pending';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(text,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class _TeamRow extends StatelessWidget {
  final TipTeam team;
  final int? score;
  final double crest;
  const _TeamRow({required this.team, this.score, this.crest = 22});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          TeamLogo(team.logo, size: crest),
          const SizedBox(width: 10),
          Expanded(
            child: Text(team.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w600, color: C.ink)),
          ),
          if (score != null)
            Text('$score',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800, color: C.ink)),
        ],
      );
}

class _TipCard extends StatelessWidget {
  final TipItem tip;
  final VoidCallback onTap;
  const _TipCard({required this.tip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final finished = tip.status == 'won' || tip.status == 'lost';
    final when = finished ? 'Full time' : formatClock(tip.kick);
    final top = tip.leagueName.isEmpty ? when : '${tip.leagueName} · $when';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Material(
        color: C.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: C.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(top, style: TextStyle(fontSize: 12, color: C.muted)),
                const SizedBox(height: 10),
                _TeamRow(team: tip.home, score: tip.scoreHome),
                const SizedBox(height: 8),
                _TeamRow(team: tip.away, score: tip.scoreAway),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: C.border),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: tip.label,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: C.ink)),
                          TextSpan(
                              text: '  ${tip.isStrong ? 'Strong' : 'Good'}',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: tip.isStrong ? _kGold : C.muted)),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusPill(tip.status),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- analysis

/// Why one tip was picked: the checks and the goals of the last 5 matches.
class TipAnalysisScreen extends StatelessWidget {
  final TipItem tip;
  const TipAnalysisScreen(this.tip, {super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back, color: C.ink),
                    ),
                    Text('Tip analysis',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: C.ink)),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  children: [
                    _topBox(),
                    if (_banner() != null) ...[
                      const SizedBox(height: 12),
                      _banner()!,
                    ],
                    const SizedBox(height: 20),
                    _title('Why we picked it'),
                    ..._reasons(),
                    if (tip.goalsHome != null && tip.goalsAway != null) ...[
                      const SizedBox(height: 20),
                      _title('Goals in the last 5 matches'),
                      Text('Total goals in each match, newest first.',
                          style: TextStyle(fontSize: 13, color: C.muted)),
                      const SizedBox(height: 10),
                      _goalsRow(tip.home.name, tip.goalsHome!),
                      const SizedBox(height: 10),
                      _goalsRow(tip.away.name, tip.goalsAway!),
                    ],
                    const SizedBox(height: 24),
                    Text('$_kFooter Play responsibly.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: C.muted)),
                  ],
                ),
              ),
              // A small banner ad stays at the bottom. It takes no space until
              // an ad has loaded.
              Container(
                width: double.infinity,
                color: C.nav,
                child: const Center(child: AdBanner()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: C.ink)),
      );

  Widget _topBox() {
    final when = tip.leagueName.isEmpty
        ? formatClock(tip.kick)
        : '${tip.leagueName} · ${formatClock(tip.kick)}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(when, style: TextStyle(fontSize: 12, color: C.muted)),
          const SizedBox(height: 10),
          _TeamRow(team: tip.home, score: tip.scoreHome, crest: 26),
          const SizedBox(height: 8),
          _TeamRow(team: tip.away, score: tip.scoreAway, crest: 26),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: C.border),
          ),
          Text(tip.label,
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: C.ink)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                    'Passed ${tip.passed} of ${tip.total} checks · ${tip.isStrong ? 'Strong' : 'Good'}',
                    style: TextStyle(fontSize: 13, color: C.muted)),
              ),
              _StatusPill(tip.status),
            ],
          ),
        ],
      ),
    );
  }

  Widget? _banner() {
    if (tip.status == 'void') {
      return _bannerBox(C.muted, Icons.remove_circle_outline,
          'Void. The match did not finish, so this tip is not counted.');
    }
    if ((tip.status == 'won' || tip.status == 'lost') && tip.hasScore) {
      final won = tip.status == 'won';
      final goals = tip.scoreHome! + tip.scoreAway!;
      return _bannerBox(
          won ? _green : _red,
          won ? Icons.check_circle_outline : Icons.cancel_outlined,
          '${won ? 'Won' : 'Lost'}. Final score ${tip.scoreHome} - ${tip.scoreAway}, $goals ${goals == 1 ? 'goal' : 'goals'}.');
    }
    return null;
  }

  Widget _bannerBox(Color color, IconData icon, String text) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
            ),
          ],
        ),
      );

  List<Widget> _reasons() {
    final reasons = tip.reasons;
    if (reasons == null || reasons.isEmpty) {
      return [
        Text('The reasons are kept for 2 days after the match.',
            style: TextStyle(fontSize: 13, color: C.muted)),
      ];
    }
    return [
      for (final r in reasons)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(r.ok ? Icons.check_circle : Icons.remove_circle_outline,
                    size: 22, color: r.ok ? _green : C.muted),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: C.ink)),
                    const SizedBox(height: 2),
                    Text(r.text,
                        style: TextStyle(fontSize: 13, color: C.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _goalsRow(String name, List<int> goals) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final g in goals)
              Container(
                width: 42,
                height: 42,
                margin: const EdgeInsets.only(right: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: C.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: C.border),
                ),
                child: Text('$g',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, color: C.ink)),
              ),
          ],
        ),
      ],
    );
  }
}

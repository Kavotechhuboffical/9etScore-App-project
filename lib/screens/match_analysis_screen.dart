import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../match_detail.dart';
import '../match_insight.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/ad_banner.dart';
import '../widgets/match_tile.dart' show TeamLogo;

Color get _green => C.dark ? const Color(0xFF3DD68C) : const Color(0xFF1F9D55);
Color get _red => C.dark ? const Color(0xFFFF6B6B) : const Color(0xFFD64545);
Color get _amber => C.dark ? const Color(0xFFE0A93B) : const Color(0xFFB7791F);
const _teal = Color(0xFF1BB3A6);

/// Reads the recent matches of both teams and says in plain words what they
/// suggest. A guide from past results, never a promise.
class MatchAnalysisScreen extends StatelessWidget {
  final MatchItem match;
  final MatchDetail detail;
  const MatchAnalysisScreen(this.match, this.detail, {super.key});

  @override
  Widget build(BuildContext context) {
    final insight = buildInsight(detail);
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
                    Expanded(
                      child: Text('Match analysis',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                    ),
                    IconButton(
                      tooltip: 'About this analysis',
                      onPressed: () => _showInfo(context),
                      icon: Icon(Icons.info_outline, color: C.ink),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _teams(),
                    const _Band('What the recent matches suggest'),
                    if (insight.lines.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                            'Not enough recent matches to say much about this one yet.',
                            style: TextStyle(fontSize: 14, color: C.muted)),
                      )
                    else
                      for (final l in insight.lines) _line(l),
                    if (insight.home.games > 0 || insight.away.games > 0) ...[
                      const _Band('Recent form'),
                      _formRow(match.home, insight.home),
                      _formRow(match.away, insight.away),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Text(
                            'Oldest on the left, newest on the right. W is a win, D a draw, L a loss.',
                            style: TextStyle(fontSize: 12, color: C.muted)),
                      ),
                    ],
                    const SizedBox(height: 28),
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

  Widget _teams() {
    Widget row(Team t) => Row(
          children: [
            TeamLogo(t.logo, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w600, color: C.ink)),
            ),
          ],
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(formatClock(match.kickoff),
              style: TextStyle(fontSize: 13, color: C.muted)),
          const SizedBox(height: 10),
          row(match.home),
          const SizedBox(height: 10),
          row(match.away),
        ],
      ),
    );
  }

  IconData _icon(InsightKind k) => switch (k) {
        InsightKind.goals => Icons.sports_soccer,
        InsightKind.bothScore => Icons.compare_arrows,
        InsightKind.form => Icons.trending_up,
        InsightKind.meetings => Icons.history,
      };

  Widget _line(InsightLine l) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _teal.withValues(alpha: 0.14),
            ),
            child: Icon(_icon(l.kind), size: 19, color: _teal),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.title,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: C.ink)),
                const SizedBox(height: 3),
                Text(l.detail,
                    style: TextStyle(fontSize: 14, height: 1.35, color: C.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dot(String r) {
    final color = r == 'W' ? _green : (r == 'L' ? _red : C.muted);
    return Container(
      width: 26,
      height: 26,
      margin: const EdgeInsets.only(right: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: Text(r,
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }

  Widget _formRow(Team t, FormSummary f) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TeamLogo(t.logo, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(t.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: C.ink)),
              ),
              if (f.scoredGames > 0)
                Text('${f.avgGoals.toStringAsFixed(1)} goals a match',
                    style: TextStyle(fontSize: 12, color: C.muted)),
            ],
          ),
          const SizedBox(height: 10),
          if (f.results.isEmpty)
            Text('No recent matches',
                style: TextStyle(fontSize: 13, color: C.muted))
          else
            Row(children: [for (final r in f.results.reversed) _dot(r)]),
        ],
      ),
    );
  }

  void _showInfo(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.warning_amber_rounded, size: 22, color: _amber),
                  const SizedBox(width: 10),
                  Text('Before you rely on this',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: C.ink)),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                  'This is a guide from past results, not a promise. Football is unpredictable, and anything can happen on the day. Never risk money you cannot afford to lose. 18+ only.',
                  style: TextStyle(fontSize: 14, height: 1.45, color: C.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Band extends StatelessWidget {
  final String text;
  const _Band(this.text);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: C.adBg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: C.muted)),
      );
}

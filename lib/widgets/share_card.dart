import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../services.dart';
import 'goal_score.dart';
import 'match_tile.dart';
import 'tip_motion.dart' show showPopDialog;

// The card has its own fixed brand look so it reads the same on every phone,
// whatever theme the sender uses.
const _navy = Color(0xFF0D2D42);
const _navyDeep = Color(0xFF081D2B);
const _teal = Color(0xFF1BB3A6);
const _gold = Color(0xFFC89A3A);

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// The short line that goes with the picture, e.g. "Arsenal 2-1 Chelsea (FT)".
String shareText(MatchItem m, String leagueName) {
  final String what;
  if (m.notStarted) {
    what = '${m.home.name} vs ${m.away.name}';
  } else {
    what = '${m.home.name} ${m.homeScore ?? 0}-${m.awayScore ?? 0} '
        '${m.away.name}';
  }
  final status = m.notStarted ? '' : ' (${_statusWord(m)})';
  return '$what$status\n$leagueName';
}

String _statusWord(MatchItem m) {
  if (m.isHalfTime) return 'HT';
  if (m.isLive) return m.statusLabel;
  return m.statusLabel;
}

String _pill(MatchItem m) {
  if (m.isHalfTime) return 'HALF TIME';
  if (m.isLive) return 'LIVE ${m.statusLabel}';
  if (m.isFinished) {
    final s = m.statusLabel;
    return s == 'FT' ? 'FULL TIME' : s.toUpperCase();
  }
  final k = m.kickoff;
  return '${_weekdays[k.weekday - 1]} ${k.day} ${_months[k.month - 1]}'
      .toUpperCase();
}

/// Opens a preview of the score card with a Share button.
void showShareCard(
  BuildContext context,
  MatchItem match, {
  List<String> homeScorers = const [],
  List<String> awayScorers = const [],
}) {
  showPopDialog<void>(
    context,
    (_) => _ShareDialog(match, homeScorers, awayScorers),
  );
}

class _ShareDialog extends StatefulWidget {
  final MatchItem match;
  final List<String> homeScorers;
  final List<String> awayScorers;
  const _ShareDialog(this.match, this.homeScorers, this.awayScorers);

  @override
  State<_ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<_ShareDialog> {
  final GlobalKey _boundary = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final object = _boundary.currentContext?.findRenderObject();
      if (object is! RenderRepaintBoundary) throw StateError('no card');
      final image = await object.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('no image');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/9etscore_${widget.match.id}.png');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: shareText(widget.match, api.leagueName(widget.match.leagueCode)),
      );
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Could not share right now. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: _boundary,
              child: ScoreCard(
                widget.match,
                homeScorers: widget.homeScorers,
                awayScorers: widget.awayScorers,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _share,
                icon: const Icon(Icons.share),
                label: Text(_busy ? 'Preparing...' : 'Share'),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The picture that gets shared. Fixed width, fixed colours.
class ScoreCard extends StatelessWidget {
  final MatchItem match;
  final List<String> homeScorers;
  final List<String> awayScorers;

  const ScoreCard(
    this.match, {
    super.key,
    this.homeScorers = const [],
    this.awayScorers = const [],
  });

  @override
  Widget build(BuildContext context) {
    final m = match;
    final big = m.notStarted
        ? '${m.kickoff.hour.toString().padLeft(2, '0')}:'
            '${m.kickoff.minute.toString().padLeft(2, '0')}'
        : '';
    // The picture has a fixed size, so the phone's text size is not applied.
    return MediaQuery.withNoTextScaling(
      child: Container(
      width: 340,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_navy, _navyDeep],
        ),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'Inter', color: Colors.white),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Text('9ETSCORE',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                        color: _teal)),
                const Spacer(),
                Flexible(
                  child: Text(api.leagueName(m.leagueCode),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70)),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _side(m.home, homeScorers)),
                SizedBox(
                  width: 112,
                  child: Column(
                    children: [
                      const SizedBox(height: 14),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: m.notStarted
                            ? Text(big,
                                style: const TextStyle(
                                    fontSize: 34, fontWeight: FontWeight.w800))
                            : Text.rich(
                                TextSpan(
                                  style: const TextStyle(
                                      fontFamily: scoreFont,
                                      fontSize: 38,
                                      fontWeight: FontWeight.w700),
                                  children: [
                                    TextSpan(
                                        text: '${m.homeScore ?? 0}',
                                        style: const TextStyle(color: _teal)),
                                    const TextSpan(
                                        text: ' : ',
                                        style:
                                            TextStyle(color: Colors.white54)),
                                    TextSpan(
                                        text: '${m.awayScore ?? 0}',
                                        style: const TextStyle(color: _gold)),
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: m.isLive ? const Color(0xFFD64545) : _gold,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(_pill(m),
                            style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: Colors.white)),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _side(m.away, awayScorers)),
              ],
            ),
            const SizedBox(height: 22),
            Container(height: 1, color: Colors.white12),
            const SizedBox(height: 10),
            const Text('Live scores on 9etScore',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white54)),
          ],
        ),
      ),
    ),
    );
  }

  Widget _side(Team t, List<String> scorers) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
              shape: BoxShape.circle, color: Colors.white),
          child: TeamLogo(t.logo, size: 42),
        ),
        const SizedBox(height: 8),
        Text(t.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        for (final s in scorers.take(4))
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(s,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Colors.white60)),
          ),
      ],
    );
  }
}

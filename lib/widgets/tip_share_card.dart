import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart' show formatClock;
import '../tips.dart';
import 'match_tile.dart' show TeamLogo;
import 'tip_motion.dart' show showPopDialog;

// Same fixed brand look as the score card, so it reads the same on every phone.
const _navy = Color(0xFF0D2D42);
const _navyDeep = Color(0xFF081D2B);
const _teal = Color(0xFF1BB3A6);
const _gold = Color(0xFFC89A3A);
const _win = Color(0xFF3DD68C);
const _loss = Color(0xFFFF6B6B);

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// The short line that goes with the picture.
String tipShareText(TipItem t) =>
    'Tip on 9etScore: ${t.label}\n${t.home.name} v ${t.away.name}';

/// Opens a preview of the tip card with a Share button.
void showTipShareCard(BuildContext context, TipItem tip) {
  showPopDialog<void>(context, (_) => _TipShareDialog(tip));
}

class _TipShareDialog extends StatefulWidget {
  final TipItem tip;
  const _TipShareDialog(this.tip);

  @override
  State<_TipShareDialog> createState() => _TipShareDialogState();
}

class _TipShareDialogState extends State<_TipShareDialog> {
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
      final file = File('${dir.path}/9etscore_tip_${widget.tip.id}.png');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: tipShareText(widget.tip),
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
            RepaintBoundary(key: _boundary, child: TipShareCard(widget.tip)),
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
              child:
                  const Text('Close',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The picture that gets shared: the teams, the tip, and the lock time or the
/// result. Fixed width, fixed colours. No odds, no money.
class TipShareCard extends StatelessWidget {
  final TipItem tip;
  const TipShareCard(this.tip, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = tip;
    final k = t.kick;
    final date = '${_weekdays[k.weekday - 1]} ${k.day} ${_months[k.month - 1]}'
        .toUpperCase();

    String statusText;
    Color statusColor;
    switch (t.status) {
      case 'won':
        statusText = t.hasScore
            ? 'Won, final ${t.scoreHome} - ${t.scoreAway}'
            : 'Won';
        statusColor = _win;
      case 'lost':
        statusText = t.hasScore
            ? 'Lost, final ${t.scoreHome} - ${t.scoreAway}'
            : 'Lost';
        statusColor = _loss;
      case 'void':
        statusText = 'Void, the match did not finish';
        statusColor = Colors.white70;
      default:
        statusText = t.locked == null
            ? 'Locked before kick-off'
            : 'Locked before kick-off · ${formatClock(t.locked!)}';
        statusColor = Colors.white70;
    }

    return Container(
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
                  child: Text(t.leagueName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _side(t.home)),
                SizedBox(
                  width: 84,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Text(date,
                          style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: Colors.white60)),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(formatClock(k),
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _side(t.away)),
              ],
            ),
            const SizedBox(height: 20),
            Container(height: 1, color: Colors.white12),
            const SizedBox(height: 16),
            Text(t.label,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _pill(t.tier == 'bold' ? 'BOLD' : 'SAFE', _gold),
                const SizedBox(width: 8),
                _pill(t.isStrong ? 'STRONG' : 'GOOD', Colors.white24),
              ],
            ),
            const SizedBox(height: 14),
            Text(statusText,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: statusColor)),
            const SizedBox(height: 16),
            Container(height: 1, color: Colors.white12),
            const SizedBox(height: 10),
            const Text('Football tips on 9etScore',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white54)),
            const SizedBox(height: 3),
            const Text('Analysis from past results, not a promise. 18+ only.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: Colors.white38)),
          ],
        ),
      ),
    );
  }

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text,
            style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: Colors.white)),
      );

  Widget _side(TipTeam team) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration:
              const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
          child: TeamLogo(team.logo, size: 42),
        ),
        const SizedBox(height: 8),
        Text(team.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

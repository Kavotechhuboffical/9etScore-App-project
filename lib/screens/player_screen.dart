import 'package:flutter/material.dart';

import '../services.dart';
import '../theme.dart';
import '../widgets/goal_score.dart';
import '../widgets/match_tile.dart' show TeamLogo;

void openPlayer(
  BuildContext context, {
  required String code,
  required String id,
  required String name,
  required String team,
  int? goals,
  String jersey = '',
  String position = '',
  String? logo,
}) {
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          PlayerScreen(
          code, id, name, team, goals, jersey, position, logo)));
}

/// One player. What the app already knows shows at once; age, country and
/// size are added when the feed has them.
class PlayerScreen extends StatefulWidget {
  final String code;
  final String id;
  final String name;
  final String team;
  final int? goals;
  final String jersey;
  final String position;
  final String? logo;
  const PlayerScreen(this.code, this.id, this.name, this.team, this.goals,
      this.jersey, this.position, this.logo,
      {super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  Map<String, dynamic> _info = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var info = const <String, dynamic>{};
    try {
      info = await api.player(widget.code, widget.id);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _info = info;
      _loading = false;
    });
  }

  String _text(String key) => _info[key]?.toString() ?? '';

  /// The player's photo address: the one the feed sends, or ESPN's standard
  /// headshot address built from the player id. Null when there is neither.
  String? _photoUrl() {
    final h = _info['headshot'];
    if (h is Map) {
      final href = h['href']?.toString() ?? '';
      if (href.startsWith('http')) return href.replaceFirst('http://', 'https://');
    }
    if (widget.id.isEmpty) return null;
    return 'https://a.espncdn.com/i/headshots/soccer/players/full/${widget.id}.png';
  }

  /// The player's photo (or initials) in a circle, with the club badge on its corner.
  Widget _avatar() {
    final parts = widget.name.trim().split(RegExp(r'\s+'));
    var initials = parts.first.characters.take(1).toString();
    if (parts.length > 1) {
      initials += parts.last.characters.take(1).toString();
    }
    final letters = Text(initials.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
            fontSize: 30, fontWeight: FontWeight.w800, color: C.primary));
    final photo = _photoUrl();
    return SizedBox(
      width: 96,
      height: 92,
      child: Stack(
        children: [
          Container(
            width: 88,
            height: 88,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: C.primarySoft,
              border: Border.all(color: C.primary, width: 2),
            ),
            // The photo when there is one. The initials stay while it loads
            // and when the feed has no photo for this player.
            child: photo == null
                ? letters
                : Image.network(
                    photo,
                    width: 88,
                    height: 88,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorBuilder: (_, __, ___) => letters,
                    loadingBuilder: (_, child, progress) =>
                        progress == null ? child : letters,
                  ),
          ),
          if (widget.logo != null && widget.logo!.isNotEmpty)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: Colors.white),
                child: TeamLogo(widget.logo, size: 26),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pos = _info['position'];
    final position = pos is Map
        ? (pos['displayName']?.toString() ?? widget.position)
        : widget.position;
    final number = widget.jersey.isNotEmpty ? widget.jersey : _text('jersey');
    final facts = <(String, String)>[
      ('Position', position),
      ('Shirt number', number),
      ('Age', _text('age')),
      ('Country', _text('citizenship')),
      ('Height', _text('displayHeight')),
      ('Weight', _text('displayWeight')),
    ].where((f) => f.$2.isNotEmpty).toList();

    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(backgroundColor: C.bg),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Align(alignment: Alignment.centerLeft, child: _avatar()),
          const SizedBox(height: 16),
          Text(widget.name,
              style: TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w800, color: C.ink)),
          const SizedBox(height: 4),
          Text(widget.team, style: TextStyle(fontSize: 15, color: C.muted)),
          if (widget.goals != null) ...[
            const SizedBox(height: 24),
            Text('${widget.goals}',
                style: TextStyle(
                    fontFamily: scoreFont,
                    fontSize: 56,
                    fontWeight: FontWeight.w700,
                    color: C.primary)),
            Text('League goals this season',
                style: TextStyle(fontSize: 13, color: C.muted)),
          ],
          const SizedBox(height: 20),
          for (final f in facts) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  Expanded(
                      child: Text(f.$1,
                          style: TextStyle(fontSize: 14, color: C.muted))),
                  const SizedBox(width: 12),
                  Flexible(
                      child: Text(f.$2,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: C.ink))),
                ],
              ),
            ),
            Divider(height: 1, color: C.border),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_info.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text('More details are not available for this player.',
                  style: TextStyle(fontSize: 13, color: C.muted)),
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../services.dart';
import '../theme.dart';
import 'match_tile.dart';

/// A competition's logo. Looks the address up once, then keeps it. Until it
/// arrives (or when there is none) a round letter badge is shown.
class LeagueLogo extends StatefulWidget {
  final String code;
  final double size;
  const LeagueLogo(this.code, {super.key, this.size = 28});

  @override
  State<LeagueLogo> createState() => _LeagueLogoState();
}

class _LeagueLogoState extends State<LeagueLogo> {
  String? _url;

  @override
  void initState() {
    super.initState();
    _url = api.leagueLogos[widget.code];
    if (_url == null) _find();
  }

  @override
  void didUpdateWidget(LeagueLogo old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) {
      _url = api.leagueLogos[widget.code];
      if (_url == null) _find();
    }
  }

  Future<void> _find() async {
    final code = widget.code;
    final url = await api.resolveLeagueLogo(code);
    if (!mounted || code != widget.code || url == null) return;
    setState(() => _url = url);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final url = _url;
    if (url != null) return TeamLogo(url, size: size);
    final name = api.leagueName(widget.code);
    final letter = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: C.primarySoft, shape: BoxShape.circle),
      child: Text(letter,
          style: TextStyle(
              fontSize: size * 0.45,
              fontWeight: FontWeight.w800,
              color: C.primary)),
    );
  }
}

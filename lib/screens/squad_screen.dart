import 'package:flutter/material.dart';

import '../models.dart';
import '../services.dart';
import '../theme.dart';
import 'player_screen.dart';

/// All players of one team, grouped by position, with a name search.
class SquadScreen extends StatefulWidget {
  final String code;
  final Team team;
  const SquadScreen(this.code, this.team, {super.key});

  @override
  State<SquadScreen> createState() => _SquadScreenState();
}

class _SquadScreenState extends State<SquadScreen> {
  late Future<List<Map<String, dynamic>>> _load = _fetch();
  String _find = '';

  Future<List<Map<String, dynamic>>> _fetch() =>
      api.squad(widget.code, widget.team.id);

  Widget _note(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(text,
              textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        foregroundColor: C.ink,
        title: const Text('Squad'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _load,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() {
                    _load = _fetch();
                  }),
                  child: const Text('Could not load. Tap to try again.'),
                ),
              );
            }
            final all = snap.data;
            if (all == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (all.isEmpty) return _note('No squad list for this team.');
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  onChanged: (v) =>
                      setState(() => _find = v.trim().toLowerCase()),
                  style: TextStyle(color: C.ink),
                  decoration: const InputDecoration(
                      hintText: 'Search player',
                      prefixIcon: Icon(Icons.search)),
                ),
              ),
              Expanded(child: _list(all)),
            ]);
          },
        ),
      ),
    );
  }

  Widget _list(List<Map<String, dynamic>> all) {
    final shown = [
      for (final p in all)
        if ('${p['name']}'.toLowerCase().contains(_find)) p
    ];
    if (shown.isEmpty) return _note('No player found.');
    const groups = {
      'G': 'Goalkeepers',
      'D': 'Defenders',
      'M': 'Midfielders',
      'F': 'Forwards',
      '': 'Others',
    };
    return ListView(children: [
      for (final g in groups.entries)
        if (shown.any((p) => p['group'] == g.key)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(g.value,
                style:
                    TextStyle(fontWeight: FontWeight.w700, color: C.primary)),
          ),
          for (final p in shown.where((p) => p['group'] == g.key))
            ListTile(
              leading: SizedBox(
                width: 32,
                child: Text('${p['jersey']}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: C.muted)),
              ),
              title: Text('${p['name']}', style: TextStyle(color: C.ink)),
              onTap: () => openPlayer(context,
                  code: widget.code,
                  id: '${p['id']}',
                  name: '${p['name']}',
                  team: widget.team.name,
                  jersey: '${p['jersey']}',
                  position: '${p['position']}',
                  logo: widget.team.logo),
            ),
        ],
    ]);
  }
}

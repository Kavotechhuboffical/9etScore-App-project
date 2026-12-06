import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models.dart';
import '../reminders.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';

/// Shown once, the first time the app opens: pick competitions, follow teams,
/// choose whether to get kick-off reminders. Everything can be skipped and
/// changed later in Settings.
class OnboardingScreen extends StatefulWidget {
  /// Called when the person finishes or skips.
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  final Set<String> _comps = {...settings.picks};

  // Step 2: teams of the chosen competitions, read from their tables.
  final Map<String, List<StandingRow>> _teams = {};
  bool _teamsLoading = false;
  bool _teamsFailed = false;
  int _teamsReq = 0;

  bool _askingPermission = false;

  /// Competitions whose teams are offered when nothing was picked.
  static const _fallbackCodes = ['eng.1', 'esp.1', 'ita.1', 'ger.1'];

  List<LeagueInfo> get _teamLeagues {
    final chosen = [
      for (final l in popularCompetitions)
        if (_comps.contains(l.code)) l,
    ];
    if (chosen.isNotEmpty) return chosen.take(4).toList();
    return [
      for (final c in _fallbackCodes)
        popularCompetitions.firstWhere((l) => l.code == c),
    ];
  }

  Future<void> _loadTeams() async {
    final req = ++_teamsReq;
    final leaguesToLoad = _teamLeagues;
    setState(() {
      _teamsLoading = true;
      _teamsFailed = false;
    });
    var okCount = 0;
    await Future.wait(leaguesToLoad.map((l) async {
      try {
        final saved = await api.cachedStandings(l.code);
        if (mounted && req == _teamsReq && saved != null && saved.isNotEmpty) {
          setState(() => _teams[l.code] = saved);
        }
        final fresh = await api.standingsByCode(l.code);
        okCount++;
        if (mounted && req == _teamsReq) {
          setState(() => _teams[l.code] = fresh);
        }
      } catch (_) {
        // A league that fails is simply left out.
      }
    }));
    if (!mounted || req != _teamsReq) return;
    setState(() {
      _teamsLoading = false;
      _teamsFailed = okCount == 0 && _teams.values.every((r) => r.isEmpty);
    });
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_step == 0) {
      // Save the competitions as soon as they are chosen.
      if (_comps.isNotEmpty) {
        settings.setPicks(_comps);
        settings.setPicksOnly(true);
      }
      setState(() => _step = 1);
      _loadTeams();
    } else if (_step == 1) {
      setState(() => _step = 2);
    }
  }

  void _back() {
    if (_step > 0) setState(() => _step--);
  }

  Future<void> _finish({bool remind = false}) async {
    if (remind) {
      setState(() => _askingPermission = true);
      final ok = await requestReminderPermission();
      if (ok) await settings.setReminders(true);
      if (!mounted) return;
      setState(() => _askingPermission = false);
    }
    await settings.setOnboarded(true);
    unawaited(syncReminders(force: true));
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: PopScope(
        canPop: _step == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Scaffold(
          backgroundColor: C.bg,
          body: SafeArea(
            child: Column(
              children: [
                _top(),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(
                      key: ValueKey(_step),
                      child: switch (_step) {
                        0 => _competitionsStep(),
                        1 => _teamsStep(),
                        _ => _remindersStep(),
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _top() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: _step > 0
                ? IconButton(
                    tooltip: 'Back',
                    onPressed: _back,
                    icon: Icon(Icons.arrow_back, color: C.ink),
                  )
                : null,
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _step ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _step ? C.primary : C.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 64,
            child: TextButton(
              onPressed: _askingPermission ? null : () => _finish(),
              child: Text('Skip', style: TextStyle(color: C.muted)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heading(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w800, color: C.ink)),
          const SizedBox(height: 6),
          Text(subtitle,
              style: TextStyle(fontSize: 15, height: 1.35, color: C.muted)),
        ],
      ),
    );
  }

  Widget _footer(String label, VoidCallback? onTap, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(hint,
                  style: TextStyle(fontSize: 13, color: C.muted)),
            ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: onTap,
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- step 1

  Widget _competitionsStep() {
    return Column(
      children: [
        _heading('Pick your competitions',
            'Scores and Tables will start with these. You can change them any time in Settings.'),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in popularCompetitions) _compChip(l),
              ],
            ),
          ),
        ),
        _footer(
          _comps.isEmpty ? 'Show everything' : 'Continue',
          _next,
          hint: _comps.isEmpty ? null : '${_comps.length} selected',
        ),
      ],
    );
  }

  Widget _compChip(LeagueInfo l) {
    final on = _comps.contains(l.code);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => on ? _comps.remove(l.code) : _comps.add(l.code));
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? C.primary : C.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (on) ...[
              Icon(Icons.check, size: 16, color: C.primary),
              const SizedBox(width: 6),
            ],
            Text(l.name,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: on ? C.primary : C.ink)),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- step 2

  Widget _teamsStep() {
    return Column(
      children: [
        _heading('Follow your teams',
            'Their matches go to the top of Scores. Tap a team to follow it.'),
        Expanded(child: _teamsBody()),
        ListenableBuilder(
          listenable: favorites,
          builder: (context, _) {
            final n = favorites.teams.length;
            return _footer(n == 0 ? 'Continue' : 'Continue ($n following)', _next);
          },
        ),
      ],
    );
  }

  Widget _teamsBody() {
    final withRows = [
      for (final l in _teamLeagues)
        if ((_teams[l.code] ?? const []).isNotEmpty) l,
    ];
    if (withRows.isEmpty) {
      if (_teamsLoading) return const TableSkeleton();
      if (_teamsFailed) {
        return ErrorView(busyMessage, onRetry: _loadTeams);
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('You can follow teams later from any match or table.',
              textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
        ),
      );
    }
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        children: [
          for (final l in withRows) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Text(l.name,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: C.muted)),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in _teams[l.code]!) _teamChip(r.team),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _teamChip(Team t) {
    final on = favorites.isFavorite(t.id);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        favorites.toggle(t);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(maxWidth: 220),
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: BoxDecoration(
          color: on ? C.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? C.primary : C.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TeamLogo(t.logo, size: 24),
            const SizedBox(width: 8),
            Flexible(
              child: Text(t.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: on ? C.primary : C.ink)),
            ),
            if (on) ...[
              const SizedBox(width: 6),
              Icon(Icons.star, size: 16, color: C.gold),
            ],
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- step 3

  Widget _remindersStep() {
    final n = favorites.teams.length;
    return Column(
      children: [
        _heading('Never miss kick-off',
            'Get a reminder 15 minutes before your teams play. No spam, only your teams.'),
        Expanded(
          child: Center(
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: C.primarySoft,
                border: Border.all(color: C.primaryTint, width: 2),
              ),
              child: Icon(Icons.notifications_active_outlined,
                  size: 52, color: C.primary),
            ),
          ),
        ),
        _footer(
          _askingPermission ? 'One moment…' : 'Turn on reminders',
          _askingPermission ? null : () => _finish(remind: true),
          hint: n == 0 ? 'Follow a team first and reminders will start.' : null,
        ),
        TextButton(
          onPressed: _askingPermission ? null : () => _finish(),
          child: Text('Not now', style: TextStyle(color: C.muted)),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

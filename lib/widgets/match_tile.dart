import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../screens/match_screen.dart';
import '../screens/team_screen.dart';
import '../services.dart';
import '../theme.dart';
import 'extras.dart';
import 'goal_score.dart';

/// Team crest. Saved on the phone (memory and disk), so it does not reload
/// or flash when you scroll away and come back.
///
/// On a weak network a crest can fail to download. Instead of showing the
/// grey shield straight away, it quietly tries again a few times (4 times,
/// with longer waits) and only shows the shield if the crest really is not
/// there.
class TeamLogo extends StatefulWidget {
  final String? url;
  final double size;
  const TeamLogo(this.url, {super.key, this.size = 24});

  @override
  State<TeamLogo> createState() => _TeamLogoState();
}

class _TeamLogoState extends State<TeamLogo> {
  static const _waits = [
    Duration(seconds: 3),
    Duration(seconds: 6),
    Duration(seconds: 12),
    Duration(seconds: 25),
  ];

  int _retries = 0;
  Timer? _timer;

  @override
  void didUpdateWidget(TeamLogo old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _timer?.cancel();
      _retries = 0;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleRetry() {
    if (_retries >= _waits.length) return;
    if (_timer?.isActive ?? false) return;
    _timer = Timer(_waits[_retries], () async {
      final url = widget.url;
      if (!mounted || url == null) return;
      try {
        await CachedNetworkImage.evictFromCache(url);
      } catch (_) {}
      if (!mounted) return;
      setState(() => _retries++);
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final url = widget.url;
    final blank = SizedBox(width: size, height: size);
    final fallback = SizedBox(
      width: size,
      height: size,
      child: Icon(Icons.shield_outlined, size: size, color: C.muted),
    );
    if (url == null || url.isEmpty) return fallback;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return CachedNetworkImage(
      key: ValueKey('$url#$_retries'),
      imageUrl: url,
      width: size,
      height: size,
      fit: BoxFit.contain,
      memCacheWidth: px,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, __) => blank,
      errorWidget: (_, __, ___) {
        _scheduleRetry();
        // Empty space while retries are left, the shield once they are used up.
        return _retries >= _waits.length ? fallback : blank;
      },
    );
  }
}

/// One match row: status on the left, both teams with their scores.
///
/// Live touches: the tile flashes gold when a goal goes in (a refresh brings a
/// higher score than before) and the live minute gently pulses.
class MatchTile extends StatefulWidget {
  final MatchItem match;

  /// Defaults to opening the match page.
  final VoidCallback? onTap;

  /// Optional text above the row, e.g. "Premier League · Today" in search.
  final String? caption;

  /// Tapping a crest opens that team's page. Off on the team page itself.
  final bool teamLinks;

  const MatchTile(this.match,
      {super.key, this.onTap, this.caption, this.teamLinks = true});

  @override
  State<MatchTile> createState() => _MatchTileState();
}

class _MatchTileState extends State<MatchTile> with TickerProviderStateMixin {
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Which side just scored, so only that score gets the highlight.
  bool _homeScored = false;
  bool _awayScored = false;

  MatchItem get match => widget.match;

  @override
  void initState() {
    super.initState();
    _syncPulse();
  }

  @override
  void didUpdateWidget(MatchTile old) {
    super.didUpdateWidget(old);
    // Only a tile that stays on screen and is live can show a goal. A tile
    // that appears for the first time (new day, new list) never flashes.
    if (old.match.id == match.id && match.isLive) {
      final h = goalsOf(match.homeScore) > goalsOf(old.match.homeScore);
      final a = goalsOf(match.awayScore) > goalsOf(old.match.awayScore);
      if (h || a) {
        _homeScored = h;
        _awayScored = a;
        if (!_reduceMotion) _flash.forward(from: 0);
      }
    }
    _syncPulse();
  }

  bool get _reduceMotion => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Pulse only while the ball is rolling (not at half time, not finished).
  void _syncPulse() {
    final shouldPulse = match.isLive && !match.isHalfTime;
    if (shouldPulse && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!shouldPulse && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 1;
    }
  }

  @override
  void dispose() {
    _flash.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        final live = match.isLive;
        return InkWell(
          onTap: widget.onTap ??
              () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => MatchScreen(match)),
                  ),
          onLongPress: () => showFollowSheet(context, match),
          child: AnimatedBuilder(
            animation: _flash,
            builder: (context, child) {
              // 1 right after the goal, fading to 0.
              final t = 1 - Curves.easeOut.transform(_flash.value);
              final glow = _flash.isAnimating ? t : 0.0;
              return Container(
                decoration: BoxDecoration(
                  color: glow > 0
                      ? C.gold.withValues(alpha: 0.28 * glow)
                      : null,
                  border: Border(bottom: BorderSide(color: C.border)),
                ),
                padding:
                    EdgeInsets.symmetric(
                    horizontal: 16, vertical: settings.compact ? 4 : 10),
                child: child,
              );
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.caption != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(widget.caption!,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: C.muted)),
                  ),
                Row(
                  children: [
                    SizedBox(
                      width: 62,
                      // One line always: "4:00pm" shrinks a little instead of breaking in two.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: _statusText(live),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          _teamRow(match.home, match.homeScore, _homeScored),
                          const SizedBox(height: 8),
                          _teamRow(match.away, match.awayScore, _awayScored),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statusText(bool live) {
    final text = Text(
      match.statusLabel,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: live ? C.danger : C.muted,
      ),
    );
    if (!live || _reduceMotion) return text;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1).animate(
        CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
      ),
      child: text,
    );
  }

  /// Unique per tile, so the same match shown on two tabs never shares a Hero tag.
  final Object _heroScope = Object();

  Widget _teamRow(Team team, String? goals, bool justScored) {
    final fav = favorites.isFavorite(team.id);
    final glide = widget.teamLinks &&
        team.id.isNotEmpty &&
        match.leagueCode.isNotEmpty;
    final tag = (_heroScope, team.id);
    final logo = TeamLogo(team.logo);
    final nameText = Text(
      team.name,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: settings.compact ? 13.5 : 15,
        fontWeight: fav ? FontWeight.w700 : FontWeight.w500,
        color: C.ink,
      ),
    );
    return Row(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.teamLinks
              ? () => openTeam(context, team, match.leagueCode,
                  heroTag: glide ? tag : null)
              : (widget.onTap ??
                  () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => MatchScreen(match)),
                      )),
          child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: glide ? Hero(tag: tag, child: logo) : logo,
          ),
        ),
        Expanded(
          child: glide
              ? Hero(
                  tag: (tag, 'name'),
                  child: Material(
                      type: MaterialType.transparency, child: nameText))
              : nameText,
        ),
        for (var i = 0;
            i < (identical(team, match.home) ? match.homeReds : match.awayReds);
            i++)
          Container(
            width: 8,
            height: 11,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
                color: C.danger, borderRadius: BorderRadius.circular(1.5)),
          ),
        if (fav)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(Icons.star, size: 16, color: C.gold),
          ),
        _scoreText(match.notStarted ? '' : (goals ?? ''),
            identical(team, match.home)),
      ],
    );
  }

  /// The score flips over like an airport board when that side scores.
  Widget _scoreText(String text, bool home) {
    return FlipScore(
      text,
      animate: match.isLive,
      style: TextStyle(
          fontFamily: scoreFont,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: scoreColor(home)),
    );
  }
}

/// Goals in a score string from the feed ("2"); anything unreadable is 0.
int goalsOf(String? score) => int.tryParse(score ?? '') ?? 0;

/// Bottom sheet to follow or unfollow either team of a match.
void showFollowSheet(BuildContext context, MatchItem match) {
  showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListenableBuilder(
        listenable: favorites,
        builder: (ctx, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Follow a team',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: C.ink)),
              ),
            ),
            for (final t in [match.home, match.away])
              ListTile(
                leading: TeamLogo(t.logo),
                title: Text(t.name),
                trailing: BounceStar(on: favorites.isFavorite(t.id), off: C.muted),
                onTap: () => favorites.toggle(t),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Shared error state with a retry button.
class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView(this.message, {super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off, size: 40, color: C.muted),
              const SizedBox(height: 12),
              Text(message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.ink)),
              const SizedBox(height: 12),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      );
}

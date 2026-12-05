import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../screens/match_screen.dart';
import '../services.dart';
import '../theme.dart';

/// Team crest. Saved on the phone (memory and disk), so it does not reload
/// or flash when you scroll away and come back.
class TeamLogo extends StatelessWidget {
  final String? url;
  final double size;
  const TeamLogo(this.url, {super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    final blank = SizedBox(width: size, height: size);
    final fallback = SizedBox(
      width: size,
      height: size,
      child: Icon(Icons.shield_outlined, size: size, color: C.muted),
    );
    if (url == null || url!.isEmpty) return fallback;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return CachedNetworkImage(
      imageUrl: url!,
      width: size,
      height: size,
      fit: BoxFit.contain,
      memCacheWidth: px,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, __) => blank,
      errorWidget: (_, __, ___) => fallback,
    );
  }
}

/// One match row: status on the left, both teams with their scores.
class MatchTile extends StatelessWidget {
  final MatchItem match;

  /// Defaults to opening the match page.
  final VoidCallback? onTap;

  /// Optional text above the row, e.g. "Premier League · Today" in search.
  final String? caption;

  const MatchTile(this.match, {super.key, this.onTap, this.caption});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        final live = match.isLive;
        return InkWell(
          onTap: onTap ??
              () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => MatchScreen(match)),
                  ),
          onLongPress: () => showFollowSheet(context, match),
          child: Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: C.border)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(caption!,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: C.muted)),
                  ),
                Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: Text(
                        match.statusLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: live ? C.danger : C.muted,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          _teamRow(match.home, match.homeScore),
                          const SizedBox(height: 8),
                          _teamRow(match.away, match.awayScore),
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

  Widget _teamRow(Team team, String? goals) {
    final fav = favorites.isFavorite(team.id);
    return Row(
      children: [
        TeamLogo(team.logo),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            team.name,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: fav ? FontWeight.w700 : FontWeight.w500,
              color: C.ink,
            ),
          ),
        ),
        if (fav)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(Icons.star, size: 16, color: C.gold),
          ),
        Text(
          match.notStarted ? '' : (goals ?? ''),
          style: TextStyle(
              fontSize: 15, fontWeight: FontWeight.w700, color: C.ink),
        ),
      ],
    );
  }
}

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
                trailing: Icon(
                  favorites.isFavorite(t.id) ? Icons.star : Icons.star_border,
                  color: favorites.isFavorite(t.id) ? C.gold : C.muted,
                ),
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

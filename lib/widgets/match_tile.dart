import 'package:flutter/material.dart';

import '../models.dart';
import '../services.dart';

class TeamLogo extends StatelessWidget {
  final String? url;
  final double size;
  const TeamLogo(this.url, {super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    if (url == null) {
      return Icon(Icons.shield_outlined, size: size);
    }
    return Image.network(
      url!,
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => Icon(Icons.shield_outlined, size: size),
    );
  }
}

class MatchTile extends StatelessWidget {
  final MatchItem match;
  const MatchTile(this.match, {super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final live = match.isLive;
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        return InkWell(
          onLongPress: () => _showFollowSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  child: Text(
                    match.statusLabel,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: live ? Colors.red : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      _teamRow(match.home, match.homeScore, context),
                      const SizedBox(height: 6),
                      _teamRow(match.away, match.awayScore, context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _teamRow(Team team, String? goals, BuildContext context) {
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
                fontWeight: fav ? FontWeight.bold : FontWeight.normal),
          ),
        ),
        if (fav)
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Icon(Icons.star, size: 16, color: Colors.amber),
          ),
        Text(
          match.notStarted ? '' : (goals ?? ''),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  void _showFollowSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: favorites,
          builder: (ctx, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final t in [match.home, match.away])
                ListTile(
                  leading: TeamLogo(t.logo),
                  title: Text(t.name),
                  trailing: Icon(favorites.isFavorite(t.id)
                      ? Icons.star
                      : Icons.star_border),
                  onTap: () => favorites.toggle(t),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared helpers for loading / error states.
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
              const Icon(Icons.cloud_off, size: 40),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      );
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Stores followed teams locally (id -> name).
class FavoritesStore extends ChangeNotifier {
  static const _key = 'favorite_teams_espn';
  final Map<String, String> _teams = {};

  Map<String, String> get teams => Map.unmodifiable(_teams);
  bool isFavorite(String teamId) => _teams.containsKey(teamId);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _teams
        ..clear()
        ..addAll(map.map((k, v) => MapEntry(k, v as String)));
      notifyListeners();
    }
  }

  /// Set by the app to show a short message.
  void Function(String name, bool following)? onFollow;

  Future<void> toggle(Team team) async {
    HapticFeedback.selectionClick();
    if (_teams.containsKey(team.id)) {
      _teams.remove(team.id);
    } else {
      _teams[team.id] = team.name;
    }
    notifyListeners();
    onFollow?.call(team.name, _teams.containsKey(team.id));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_teams));
  }
}

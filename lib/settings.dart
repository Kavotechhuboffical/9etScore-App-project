import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App settings, saved on the phone.
class SettingsStore extends ChangeNotifier {
  static const _kPicksOnly = 'picks_only';
  static const _kPicks = 'picked_competitions';
  static const _kLive = 'live_refresh';
  static const _kRecents = 'recent_searches';
  static const _kFab = 'search_button_pos';
  static const _kTheme = 'theme_mode';
  static const _kOnboarded = 'onboarded';
  static const _kReminders = 'kickoff_reminders';

  /// false = all available competitions, true = only [picks].
  bool picksOnly = false;
  final Set<String> picks = {};
  bool liveRefresh = true;
  final List<String> recents = [];

  /// Where the user left the floating search button (x, y), if moved.
  Offset? fabPos;

  /// system, light or dark.
  ThemeMode themeMode = ThemeMode.system;

  /// The first-run screens (competitions, teams, reminders) were completed or
  /// skipped. Starts true so nothing flashes before [load] has run.
  bool onboarded = true;

  /// A reminder shortly before a followed team kicks off.
  bool reminders = false;

  SharedPreferences? _prefs;

  Future<void> load() async {
    final p = _prefs = await SharedPreferences.getInstance();
    picksOnly = p.getBool(_kPicksOnly) ?? false;
    picks
      ..clear()
      ..addAll(p.getStringList(_kPicks) ?? const []);
    liveRefresh = p.getBool(_kLive) ?? true;
    recents
      ..clear()
      ..addAll(p.getStringList(_kRecents) ?? const []);
    final fab = p.getString(_kFab);
    if (fab != null) {
      try {
        final m = jsonDecode(fab) as Map<String, dynamic>;
        fabPos = Offset((m['x'] as num).toDouble(), (m['y'] as num).toDouble());
      } catch (_) {
        fabPos = null;
      }
    }
    themeMode = switch (p.getString(_kTheme)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    reminders = p.getBool(_kReminders) ?? false;
    // People who already picked competitions before this screen existed do not
    // need it. (main.dart also skips it when teams are already followed.)
    onboarded = p.getBool(_kOnboarded) ?? picks.isNotEmpty;
  }

  /// Should a match from this competition be shown?
  bool allows(String leagueCode) {
    // With no picks saved yet, show everything rather than a blank screen.
    if (!picksOnly || picks.isEmpty) return true;
    return picks.contains(leagueCode);
  }

  void _changed() => notifyListeners();

  Future<void> setPicksOnly(bool v) async {
    picksOnly = v;
    _changed();
    await _prefs?.setBool(_kPicksOnly, v);
  }

  Future<void> setPicks(Set<String> codes) async {
    picks
      ..clear()
      ..addAll(codes);
    _changed();
    await _prefs?.setStringList(_kPicks, picks.toList());
  }

  Future<void> setLiveRefresh(bool v) async {
    liveRefresh = v;
    _changed();
    await _prefs?.setBool(_kLive, v);
  }

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode = m;
    _changed();
    await _prefs?.setString(_kTheme, m.name);
  }

  Future<void> setOnboarded(bool v) async {
    onboarded = v;
    _changed();
    await _prefs?.setBool(_kOnboarded, v);
  }

  Future<void> setReminders(bool v) async {
    reminders = v;
    _changed();
    await _prefs?.setBool(_kReminders, v);
  }

  Future<void> addRecent(String q) async {
    final t = q.trim();
    if (t.isEmpty) return;
    recents
      ..removeWhere((r) => r.toLowerCase() == t.toLowerCase())
      ..insert(0, t);
    if (recents.length > 8) recents.removeRange(8, recents.length);
    _changed();
    await _prefs?.setStringList(_kRecents, recents);
  }

  Future<void> clearRecents() async {
    recents.clear();
    _changed();
    await _prefs?.remove(_kRecents);
  }

  /// Saved without notifying: the button already shows the new spot.
  Future<void> saveFabPos(Offset pos) async {
    fabPos = pos;
    await _prefs?.setString(_kFab, jsonEncode({'x': pos.dx, 'y': pos.dy}));
  }
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart' as models;

/// App settings, saved on the phone.
class SettingsStore extends ChangeNotifier {
  static const _kPicksOnly = 'picks_only';
  static const _kPicks = 'picked_competitions';
  static const _kRecents = 'recent_searches';
  static const _kFab = 'search_button_pos';
  static const _kTheme = 'theme_mode';
  static const _kOnboarded = 'onboarded';
  static const _kReminders = 'kickoff_reminders';
  static const _kNotifOff = 'notif_off';
  static const _kClock = 'clock_format';
  static const _kTips = 'tips_enabled';

  /// false = all available competitions, true = only [picks].
  bool picksOnly = false;
  final Set<String> picks = {};
  /// Built in and always on (no switch any more). Live scores and match
  /// pages refresh by themselves.
  final bool liveRefresh = true;
  final List<String> recents = [];

  /// Where the user left the floating search button (x, y), if moved.
  Offset? fabPos;

  /// system, light or dark.
  ThemeMode themeMode = ThemeMode.system;
  bool pureBlack = false;

  /// Smaller match rows.
  bool compact = false;

  /// The first-run screens (competitions, teams, reminders) were completed or
  /// skipped. Starts true so nothing flashes before [load] has run.
  bool onboarded = true;

  /// The animated how-to pages were finished or skipped.
  bool tutorialSeen = false;

  /// A reminder shortly before a followed team kicks off.
  bool reminders = false;

  /// Notification switches the person turned off. Everything else is on.
  /// (Kickoff reminders keep their own [reminders] flag.) These only record
  /// the choice for now; the server that sends them comes later.
  final Set<String> notifOff = {};

  /// system (follow the phone), 12 or 24.
  String timeFormat = 'system';

  /// Show the Tips tab in the bottom bar.
  bool tipsEnabled = true;

  bool notifOn(String key) => !notifOff.contains(key);

  Future<void> setNotif(String key, bool on) async {
    if (on) {
      notifOff.remove(key);
    } else {
      notifOff.add(key);
    }
    _changed();
    await _prefs?.setStringList(_kNotifOff, notifOff.toList());
  }

  SharedPreferences? _prefs;

  Future<void> load() async {
    final p = _prefs = await SharedPreferences.getInstance();
    picksOnly = p.getBool(_kPicksOnly) ?? false;
    picks
      ..clear()
      ..addAll(p.getStringList(_kPicks) ?? const []);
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
    compact = p.getBool('compact_rows') ?? false;
    pureBlack = p.getString(_kTheme) == 'black';
    themeMode = switch (p.getString(_kTheme)) {
      'light' => ThemeMode.light,
      'dark' || 'black' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    reminders = p.getBool(_kReminders) ?? false;
    tutorialSeen = p.getBool('tutorial_seen') ?? false;
    timeFormat = p.getString(_kClock) ?? 'system';
    tipsEnabled = p.getBool(_kTips) ?? true;
    models.clockFormat = timeFormat;
    notifOff
      ..clear()
      ..addAll(p.getStringList(_kNotifOff) ?? const []);
    // People who already picked competitions before this screen existed do not
    // need it. (main.dart also skips it when teams are already followed.)
    onboarded = p.getBool(_kOnboarded) ?? picks.isNotEmpty;
  }

  /// Every competition is shown. Picked competitions are only moved up
  /// (see the Scores and Tables screens), never hidden.
  bool allows(String leagueCode) => true;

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

  Future<void> setCompact(bool v) async {
    compact = v;
    _changed();
    await _prefs?.setBool('compact_rows', v);
  }

  Future<void> setThemeMode(ThemeMode m, {bool black = false}) async {
    themeMode = m;
    pureBlack = black;
    _changed();
    await _prefs?.setString(_kTheme, black ? 'black' : m.name);
  }

  Future<void> setTimeFormat(String v) async {
    timeFormat = v;
    models.clockFormat = v;
    _changed();
    await _prefs?.setString(_kClock, v);
  }

  Future<void> setTipsEnabled(bool v) async {
    tipsEnabled = v;
    _changed();
    await _prefs?.setBool(_kTips, v);
  }

  Future<void> setOnboarded(bool v) async {
    onboarded = v;
    _changed();
    await _prefs?.setBool(_kOnboarded, v);
  }

  Future<void> setTutorialSeen() async {
    tutorialSeen = true;
    _changed();
    await _prefs?.setBool('tutorial_seen', true);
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

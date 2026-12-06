import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/favorites_screen.dart';
import 'screens/highlights_screen.dart';
import 'screens/scores_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/tables_screen.dart';
import 'services.dart';
import 'theme.dart';
import 'widget_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([favorites.load(), settings.load(), api.init()]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const FulltimeApp());
}

class FulltimeApp extends StatefulWidget {
  const FulltimeApp({super.key});

  @override
  State<FulltimeApp> createState() => _FulltimeAppState();
}

class _FulltimeAppState extends State<FulltimeApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    settings.addListener(_repaintAll);
  }

  @override
  void dispose() {
    settings.removeListener(_repaintAll);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Follow the phone's light/dark switch while the app is open.
  @override
  void didChangePlatformBrightness() {
    setState(() {});
    _repaintAll();
  }

  /// The app colours are read from [C] while screens build, so after a theme
  /// change every screen has to build again (their state is kept). Without
  /// this, parts of the screen stay in the old theme.
  void _repaintAll() {
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(mark);
  }

  bool get _dark {
    switch (settings.themeMode) {
      case ThemeMode.dark:
        return true;
      case ThemeMode.light:
        return false;
      case ThemeMode.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
            Brightness.dark;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final dark = _dark;
        final theme = buildTheme(dark: dark);
        return MaterialApp(
          title: 'Fulltime',
          debugShowCheckedModeBanner: false,
          theme: theme,
          darkTheme: theme,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: const _Root(),
        );
      },
    );
  }
}

/// Shows the splash for a moment (while today's scores load in the
/// background), then the app.
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    // Start loading today's matches now, so Scores is ready when the splash ends.
    final now = DateTime.now();
    api
        .fixturesByDate(DateTime(now.year, now.month, now.day))
        .then<void>((_) {}, onError: (_) {});
    // Keep the home-screen widget in step with the app (quiet, never fails).
    unawaited(syncHomeWidget());
    favorites.addListener(() => syncHomeWidget(minGap: Duration.zero));
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _splashDone = true);
    });
  }

  @override
  Widget build(BuildContext context) =>
      _splashDone ? const HomeShell() : const SplashScreen();
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = const [
      ScoresScreen(),
      TablesScreen(),
      HighlightsScreen(),
      FavoritesScreen(),
      SettingsScreen(),
    ];
    final dark = C.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: _index, children: pages),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: C.nav,
            border: Border(top: BorderSide(color: C.border)),
          ),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.sports_soccer_outlined),
                  selectedIcon: Icon(Icons.sports_soccer),
                  label: 'Scores'),
              NavigationDestination(
                  icon: Icon(Icons.leaderboard_outlined),
                  selectedIcon: Icon(Icons.leaderboard),
                  label: 'Tables'),
              NavigationDestination(
                  icon: Icon(Icons.play_circle_outline),
                  selectedIcon: Icon(Icons.play_circle),
                  label: 'Highlights'),
              NavigationDestination(
                  icon: Icon(Icons.star_outline),
                  selectedIcon: Icon(Icons.star),
                  label: 'Favorites'),
              NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings'),
            ],
          ),
        ),
      ),
    );
  }
}

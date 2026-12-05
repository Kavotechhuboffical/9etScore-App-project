import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/favorites_screen.dart';
import 'screens/highlights_screen.dart';
import 'screens/scores_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tables_screen.dart';
import 'services.dart';
import 'theme.dart';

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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Follow the phone's light/dark switch while the app is open.
  @override
  void didChangePlatformBrightness() => setState(() {});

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
          home: const HomeShell(),
        );
      },
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  // Tables and Favorites still use their old layout until they are rebuilt,
  // so they get a plain title here. Scores/Highlights/Settings own their top.
  static const _titles = ['', 'Tables', '', 'Favorites', ''];

  Widget _page(int i, Widget child) {
    if (_titles[i].isEmpty) return child;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(_titles[i],
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800)),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _page(0, const ScoresScreen()),
      _page(1, const TablesScreen()),
      _page(2, const HighlightsScreen()),
      _page(3, const FavoritesScreen()),
      _page(4, const SettingsScreen()),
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

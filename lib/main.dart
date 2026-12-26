import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';

import 'screens/favorites_screen.dart';
import 'ads/ad_offer.dart';
import 'ads/ad_observer.dart';
import 'ads/ad_service.dart';
import 'crash.dart';
import 'store.dart';
import 'push.dart';
import 'push_open.dart';
import 'push_sync.dart';
import 'remote.dart';
import 'reminders.dart';
import 'screens/highlights_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/scores_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/tables_screen.dart';
import 'screens/tips_screen.dart';
import 'screens/tutorial_screen.dart';
import 'widgets/tab_swipe.dart';
import 'services.dart';
import 'theme.dart';
import 'tips.dart';
import 'widget_sync.dart';
import 'widgets/ad_banner.dart';
import 'widgets/goal_banner.dart';
import 'widgets/extras.dart';
import 'widgets/update_required.dart';
import 'package:quick_actions/quick_actions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // First, so a crash during start up is reported too.
  await initCrashReports();
  await Future.wait([
    favorites.load(),
    settings.load(),
    api.init(),
    AdService.instance.load(),
    loadAppConfig(),
  ]);
  unawaited(refreshApp());
  // Push notifications (Firebase). Quiet: a failure never stops the app.
  unawaited(initPush());
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const GetScoreApp());
}

class GetScoreApp extends StatefulWidget {
  const GetScoreApp({super.key});

  @override
  State<GetScoreApp> createState() => _GetScoreAppState();
}

class _GetScoreAppState extends State<GetScoreApp> with WidgetsBindingObserver {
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
        C.black = settings.pureBlack;
        final theme = buildTheme(dark: dark);
        return MaterialApp(
          title: '9etScore',
          debugShowCheckedModeBanner: false,
          theme: theme,
          darkTheme: theme,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          // Fixed-width digits everywhere, so scores, minutes and tables
          // line up and never jiggle when a number changes.
          // Very large phone text is held at a size the screens can fit.
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: DefaultTextStyle.merge(
              style: const TextStyle(
                  fontFeatures: [FontFeature.tabularFigures()]),
              child: ValueListenableBuilder<AppConfig>(
                valueListenable: appConfig,
                builder: (context, config, _) => Stack(children: [
                  child ?? const SizedBox.shrink(),
                  if (config.blocks(kBuildNumber))
                    const Positioned.fill(child: UpdateRequired()),
                ]),
              ),
            ),
          ),
          navigatorKey: appNavigatorKey,
          navigatorObservers: [AdNavObserver()],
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

class _RootState extends State<_Root> with WidgetsBindingObserver {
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
    // Someone who already follows teams does not need the first-run screens.
    if (!settings.onboarded && favorites.teams.isNotEmpty) {
      settings.setOnboarded(true);
    }
    // Kick-off reminders: refresh at start, when teams change, on return.
    WidgetsBinding.instance.addObserver(this);
    favorites.addListener(_remind);
    settings.addListener(_onSettings);
    unawaited(syncReminders());
    // Push notifications: subscribe to followed teams and alert switches.
    unawaited(startPushSync());
    // Tapping a push notification opens that match.
    unawaited(startPushOpen());
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      setState(() => _splashDone = true);
      // App open ad right after the splash screen, never over the first-run
      // pages.
      if (settings.onboarded) {
        unawaited(AdService.instance.showAppOpenOnLaunch());
      }
    });
  }

  bool _remindersOn = settings.reminders;

  void _remind() => unawaited(syncReminders(force: true));

  // Only the reminders switch matters here, not theme or search changes.
  void _onSettings() {
    if (settings.reminders != _remindersOn) {
      _remindersOn = settings.reminders;
      _remind();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // App open ad when the person comes back to the app.
    if (settings.onboarded) AdService.instance.onAppLifecycle(state);
    if (state == AppLifecycleState.resumed) {
      unawaited(syncReminders());
      pushResync();
      unawaited(refreshApp());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    favorites.removeListener(_remind);
    settings.removeListener(_onSettings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_splashDone) return const SplashScreen();
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => settings.onboarded
          ? const HomeShell()
          : settings.tutorialSeen
              ? OnboardingScreen(onDone: () => setState(() {}))
              : TutorialScreen(onDone: settings.setTutorialSeen),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

/// One tab of the bottom bar.
class _Tab {
  final String id;
  final Widget page;
  final NavigationDestination destination;
  const _Tab(this.id, this.page, this.destination);
}

class _HomeShellState extends State<HomeShell> {
  // The open tab, by name (the Tips tab can come and go).
  String _tab = 'scores';
  // The tab bar (not the banner ad) slides away while the person scrolls
  // down a list and comes back as soon as they scroll back up.
  bool _barVisible = true;

  // One key per tab, so tapping the open tab again can find its list.
  final Map<String, GlobalKey> _tabKeys = {};

  /// Slides the open tab's list back to the top.
  void _scrollTabToTop(String id) {
    final ctx = _tabKeys[id]?.currentContext;
    if (ctx is! Element) return;
    ScrollableState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is ScrollableState) {
        final st = e.state as ScrollableState;
        if (st.position.axis == Axis.vertical) {
          found = st;
          return;
        }
      }
      e.visitChildren(visit);
    }

    ctx.visitChildren(visit);
    final st = found;
    if (st == null || st.position.pixels <= 0) return;
    st.position.animateTo(0,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic);
  }

  bool get _showTips => settings.tipsEnabled && tipsStore.enabled;

  @override
  void initState() {
    super.initState();
    settings.addListener(_rebuild);
    tipsStore.addListener(_rebuild);
    tipsTabRequest.addListener(_onTabRequest);
    // Play Store extras (only in builds where they were ticked).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await checkForUpdate(context);
      if (mounted) await maybeAskRating(context);
    });
    favorites.onFollow = _followMessage;
    _setShortcuts();
    // Tips load quietly now, so the tab and its list are ready.
    unawaited(tipsStore.load());
    // A tapped push may have asked for a tab before this screen existed.
    final pending = tipsTabRequest.value;
    if (pending != null) {
      tipsTabRequest.value = null;
      if (pending == 'tips' && _showTips) _tab = 'tips';
    }
  }

  @override
  void dispose() {
    settings.removeListener(_rebuild);
    tipsStore.removeListener(_rebuild);
    tipsTabRequest.removeListener(_onTabRequest);
    favorites.onFollow = null;
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  void _followMessage(String name, bool following) {
    final ctx = appNavigatorKey.currentContext;
    if (ctx == null) return;
    final bar = ScaffoldMessenger.of(ctx)..hideCurrentSnackBar();
    if (!following) return;
    bar.showSnackBar(SnackBar(
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
      content: Text(settings.reminders
          ? 'You are following $name. We will remind you before the match.'
          : 'You are following $name.'),
    ));
  }

  // Long press the app icon: Live now, Tips, Favorites.
  void _setShortcuts() {
    const actions = QuickActions();
    actions.initialize((type) {
      if (!mounted) return;
      if (type == 'tips' && !_showTips) return;
      appNavigatorKey.currentState?.popUntil((r) => r.isFirst);
      setState(() {
        _tab = type == 'live' ? 'scores' : type;
        _barVisible = true;
      });
      if (type == 'live') liveRequest.value++;
    });
    actions.setShortcutItems([
      const ShortcutItem(type: 'live', localizedTitle: 'Live now'),
      if (_showTips) const ShortcutItem(type: 'tips', localizedTitle: 'Tips'),
      const ShortcutItem(type: 'favorites', localizedTitle: 'Favorites'),
    ]);
  }

  void _onTabRequest() {
    final want = tipsTabRequest.value;
    if (want == null || !mounted) return;
    tipsTabRequest.value = null;
    if (want == 'tips' && _showTips) {
      setState(() {
        _tab = 'tips';
        _barVisible = true;
      });
    }
  }

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n.direction == ScrollDirection.reverse && _barVisible) {
      setState(() => _barVisible = false);
    } else if (n.direction == ScrollDirection.forward && !_barVisible) {
      setState(() => _barVisible = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <_Tab>[
      const _Tab(
        'scores',
        ScoresScreen(),
        NavigationDestination(
          icon: Icon(Icons.sports_soccer_outlined),
          selectedIcon: Icon(Icons.sports_soccer),
          label: 'Scores',
        ),
      ),
      const _Tab(
        'tables',
        TablesScreen(),
        NavigationDestination(
          icon: Icon(Icons.leaderboard_outlined),
          selectedIcon: Icon(Icons.leaderboard),
          label: 'Tables',
        ),
      ),
      if (_showTips)
        const _Tab(
          'tips',
          TipsScreen(),
          NavigationDestination(
            icon: TipsNavIcon(),
            selectedIcon: TipsNavIcon(selected: true),
            label: 'Tips',
          ),
        ),
      const _Tab(
        'highlights',
        HighlightsScreen(),
        NavigationDestination(
          icon: Icon(Icons.play_circle_outline),
          selectedIcon: Icon(Icons.play_circle),
          label: 'Highlights',
        ),
      ),
      const _Tab(
        'favorites',
        FavoritesScreen(),
        NavigationDestination(
          icon: Icon(Icons.star_outline),
          selectedIcon: Icon(Icons.star),
          label: 'Favorites',
        ),
      ),
    ];
    final found = tabs.indexWhere((t) => t.id == _tab);
    final index = found < 0 ? 0 : found;
    final dark = C.dark;
    // Highlights already has its own big banner, so no second small one.
    final showBanner = tabs[index].id != 'highlights';
    void select(int i) {
      // Opening another tab counts as a screen for the interstitial (every
      // 6th). Highlights has its own big banner, so none when landing there.
      final id = tabs[i].id;
      if (i == index) {
        // Tapping the open tab again goes back to the top of its list.
        HapticFeedback.selectionClick();
        if (!_barVisible) setState(() => _barVisible = true);
        _scrollTabToTop(id);
        return;
      }
      if (i != index) {
        AdService.instance.countScreen();
        if (id != 'highlights') AdService.instance.maybeShowInterstitial();
      }
      setState(() {
        _tab = id;
        _barVisible = true;
      });
    }

    swipeBottomTab = (step) {
      final next = index + step;
      if (next >= 0 && next < tabs.length) select(next);
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: dark),
      child: Stack(children: [
      Scaffold(
        backgroundColor: C.bg,
        body: GoalBannerHost(
          child: SafeArea(
            bottom: false,
            child: NotificationListener<UserScrollNotification>(
              onNotification: _onScroll,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() >= 250) swipeBottomTab?.call(v < 0 ? 1 : -1);
                },
                child: FadeOnChange(
                  value: tabs[index].id,
                  child: IndexedStack(
                index: index,
                children: [
                  for (final (i, t) in tabs.indexed)
                    // Hidden tabs are told they are hidden.
                    TickerMode(
                      enabled: i == index,
                      child: KeyedSubtree(
                          key: _tabKeys.putIfAbsent(t.id, () => GlobalKey()),
                          child: t.page),
                    ),
                ],
              ),
              ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The banner always stays; once the tabs slide away it drops down
            // to cover the phone's gesture area.
            AnimatedPadding(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(
                  bottom: (_barVisible || !showBanner)
                      ? 0
                      : MediaQuery.of(context).padding.bottom),
              child: showBanner
                  ? Container(
                      width: double.infinity,
                      color: C.nav,
                      child: const Center(child: AdBanner()),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            ClipRect(
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                heightFactor: _barVisible ? 1.0 : 0.0,
                child: NavigationBar(
                  selectedIndex: index,
                  onDestinationSelected: select,
                  destinations: [for (final t in tabs) t.destination],
                ),
              ),
            ),
          ],
        ),
      ),
      const SwipeGuide(),
      ]),
    );
  }
}

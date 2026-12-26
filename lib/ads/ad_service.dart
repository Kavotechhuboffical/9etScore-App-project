import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../meta.dart';
import '../remote.dart';
import 'ad_offer.dart';
import 'ads_config.dart';

/// Starts the ads SDK once, shows the rewarded video, and keeps the
/// "no ads for 30 minutes" reward. Listen to it to hide ads while the
/// reward runs.
class AdService extends ChangeNotifier {
  AdService._() {
    // The owner switched ads on or off: banners react at once.
    appConfig.addListener(notifyListeners);
  }
  static final AdService instance = AdService._();

  static const _kAdFreeUntil = 'ad_free_until';
  static const _kFirstRun = 'first_run_ms';
  static const _kOfferSnooze = 'offer_snooze_until';
  static const _kLastAppOpen = 'last_app_open_ms';

  Future<void>? _initFuture;

  bool _canRequest = false;
  bool _privacyOptions = false;

  /// True once Google's consent check says ads may be requested.
  bool get canRequestAds => _canRequest;

  /// True where people must be able to change their choice (Europe, UK).
  bool get privacyOptionsRequired => _privacyOptions;

  RewardedAd? _rewarded;
  bool _loadingRewarded = false;
  bool _showing = false;

  // Interstitial (considered every kInterstitialEvery screens).
  InterstitialAd? _interstitial;
  DateTime? _interstitialLoadedAt;
  bool _loadingInterstitial = false;
  int _screens = 0;

  // App open ad (after the splash and when the app comes back).
  AppOpenAd? _appOpen;
  DateTime? _appOpenLoadedAt;
  bool _loadingAppOpen = false;
  bool _appOpenShownOnLaunch = false;
  DateTime? _leftAt;
  DateTime _notificationOpenedAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastFullscreenEnd = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastAppOpenShown = DateTime.fromMillisecondsSinceEpoch(0);

  int _adFreeUntil = 0;
  int _firstRun = 0;

  // The "watch a video, no ads" offer: after the 2nd interstitial of a
  // session, once per session, and not again for a day after "Not now".
  int _offerSnoozeUntil = 0;
  int _interstitialsThisSession = 0;
  bool _offeredThisSession = false;
  Timer? _adFreeTimer;

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  bool get _rewardRunning => _now() < _adFreeUntil;

  /// True while the reward is running, or while the owner has ads switched
  /// off: banners stay hidden.
  bool get adFree => !appConfig.value.adsOn || _rewardRunning;

  /// The owner's minimum time between two full screen ads.
  Duration get _gap => Duration(minutes: appConfig.value.gapMinutes);

  /// Minutes left on the reward, rounded up (0 when none is running).
  int get adFreeMinutesLeft =>
      _rewardRunning ? ((_adFreeUntil - _now()) / 60000).ceil() : 0;

  /// Reads a reward that was still running when the app closed.
  /// Called from main() before the first screen.
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _adFreeUntil = p.getInt(_kAdFreeUntil) ?? 0;
      _firstRun = p.getInt(_kFirstRun) ?? 0;
      _offerSnoozeUntil = p.getInt(_kOfferSnooze) ?? 0;
      // Remembered after the app closes, so opening it again soon shows no app open ad.
      _lastAppOpenShown =
          DateTime.fromMillisecondsSinceEpoch(p.getInt(_kLastAppOpen) ?? 0);
      if (_firstRun == 0) {
        _firstRun = _now();
        await p.setInt(_kFirstRun, _firstRun);
      }
      _scheduleEnd();
    } catch (_) {}
  }

  /// Safe to call many times; the SDK starts only once.
  Future<void> init() => _initFuture ??= _start();

  Future<void> _start() async {
    try {
      // Let the app finish opening first, so the ads library never starts
      // at the same moment as the app itself.
      await Future<void>.delayed(const Duration(seconds: 2));
      // Ask for permission first where the law needs it.
      await _askConsent();
      await _readConsent();
      unawaited(startMeta());
      if (!_canRequest) {
        _initFuture = null; // for example no network: try again later
        return;
      }
      await MobileAds.instance.initialize();
      _loadRewarded();
      _loadInterstitial();
      _loadAppOpen();
    } catch (e) {
      debugPrint('Ads could not start: $e');
      _initFuture = null;
    }
  }

  // --------------------------------------------------------------- consent

  /// Shows Google's permission message if this person needs to see it.
  Future<void> _askConsent() {
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) => finish());
        } catch (_) {
          finish();
        }
      },
      (_) => finish(),
    );
    return done.future;
  }

  /// Reads the answer. Tells listeners only when something changed.
  Future<void> _readConsent() async {
    final can = await ConsentInformation.instance.canRequestAds();
    final options = await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus() ==
        PrivacyOptionsRequirementStatus.required;
    if (can == _canRequest && options == _privacyOptions) return;
    _canRequest = can;
    _privacyOptions = options;
    notifyListeners();
  }

  /// Settings button: lets the person change their choice.
  Future<void> showPrivacyOptions() async {
    try {
      await ConsentForm.showPrivacyOptionsForm((_) async {
        // Ads loaded under the old choice are thrown away.
        _interstitial?.dispose();
        _interstitial = null;
        _appOpen?.dispose();
        _appOpen = null;
        _rewarded?.dispose();
        _rewarded = null;
        await _readConsent();
        if (_canRequest) {
          _loadRewarded();
          _loadInterstitial();
          _loadAppOpen();
        }
      });
    } catch (e) {
      debugPrint('Privacy options could not open: $e');
    }
  }

  // ---------------------------------------------------------- interstitial

  void _loadInterstitial() {
    if (!_canRequest) return;
    if (_interstitial != null || _loadingInterstitial) return;
    _loadingInterstitial = true;
    try {
      InterstitialAd.load(
        adUnitId: kInterstitialUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _interstitial = ad;
            _interstitialLoadedAt = DateTime.now();
            _loadingInterstitial = false;
          },
          onAdFailedToLoad: (error) {
            _loadingInterstitial = false;
          },
        ),
      );
    } catch (_) {
      _loadingInterstitial = false;
    }
  }

  /// Call when the person opens the app by tapping a notification. They want
  /// to see the match, so no app open ad or interstitial right now.
  void openedFromNotification() {
    _notificationOpenedAt = DateTime.now();
    _screens = 0;
  }

  bool get _justOpenedFromNotification =>
      DateTime.now().difference(_notificationOpenedAt) <
      const Duration(seconds: 10);

  /// Call once for every screen the person opens (a pushed page or a tab).
  /// It only counts; the ad is shown by [maybeShowInterstitial].
  void countScreen() => _screens++;

  /// Call at a natural pause (going back, switching tab). Shows an
  /// interstitial when [kInterstitialEvery] screens have been opened, the
  /// last full screen ad was at least the owner's gap ago and the app has
  /// been installed for [kNoInterstitialAfterInstall]. If the ad is not ready
  /// yet it is tried again at the next pause.
  void maybeShowInterstitial() {
    if (_screens < kInterstitialEvery) return;
    if (adFree || _showing || _justOpenedFromNotification) return;
    if (_firstRun == 0 ||
        _now() - _firstRun < kNoInterstitialAfterInstall.inMilliseconds) {
      return;
    }
    if (DateTime.now().difference(_lastFullscreenEnd) < _gap) {
      return;
    }
    // An old interstitial may no longer show properly: drop it and load a
    // new one for next time.
    final at = _interstitialLoadedAt;
    if (_interstitial != null &&
        (at == null || DateTime.now().difference(at) > kAdMaxAge)) {
      _interstitial?.dispose();
      _interstitial = null;
    }
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _screens = 0;
    _interstitial = null;
    _showing = true;
    ad.fullScreenContentCallback = _guarded<InterstitialAd>(ad, (watched) {
      _fullscreenEnded();
      _loadInterstitial();
      if (watched) _maybeOfferAdFree();
    });
    try {
      ad.show();
    } catch (_) {
      _fullscreenEnded();
    }
  }

  // ----------------------------------------------------------- hang guard

  static const _guardChannel = MethodChannel('getscore/ad_guard');

  /// Watches a full screen ad that was just asked to show, so a person is
  /// never stuck behind it. If it does not open within [kAdOpenTimeout], or
  /// opens but stays blank (nothing shown, often on a weak network) for
  /// [kAdBlankTimeout], it is closed and skipped. [end] runs once, with
  /// true when the ad really showed and the person closed it.
  FullScreenContentCallback<T> _guarded<T extends Ad>(
      T ad, void Function(bool watched) end) {
    var finished = false;
    Timer? timer;

    void finish({required bool watched, bool close = false}) {
      if (finished) return;
      finished = true;
      timer?.cancel();
      if (close) _closeAdScreen();
      try {
        ad.dispose();
      } catch (_) {}
      end(watched);
    }

    timer = Timer(kAdOpenTimeout, () {
      debugPrint('Ad did not open in time, skipped');
      finish(watched: false, close: true);
    });

    return FullScreenContentCallback<T>(
      onAdShowedFullScreenContent: (_) {
        timer?.cancel();
        timer = Timer(kAdBlankTimeout, () {
          debugPrint('Ad stayed blank, closed');
          finish(watched: false, close: true);
        });
      },
      onAdImpression: (_) => timer?.cancel(),
      onAdDismissedFullScreenContent: (_) => finish(watched: true),
      onAdFailedToShowFullScreenContent: (_, __) => finish(watched: false),
    );
  }

  /// Brings the app back on top, which closes a stuck ad screen. The native
  /// side is added to MainActivity by tool/setup_ad_guard.py.
  void _closeAdScreen() {
    _guardChannel.invokeMethod<void>('closeAdScreen').catchError((_) {});
  }

  /// Called when an interstitial was closed. Opens the "no ads for 30
  /// minutes" offer when it is a good moment. Never while an ad-free period
  /// is still running, even if only a second is left.
  void _maybeOfferAdFree() {
    _interstitialsThisSession++;
    if (_offeredThisSession || adFree) return;
    if (_interstitialsThisSession < 2) return;
    if (_now() < _offerSnoozeUntil) return;
    _offeredThisSession = true;
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (adFree) return;
      showAdFreeOffer();
    });
  }

  /// The person closed the offer without watching: ask again in a day.
  void offerDeclined() {
    _offerSnoozeUntil =
        _now() + const Duration(days: 1).inMilliseconds;
    SharedPreferences.getInstance()
        .then((p) => p.setInt(_kOfferSnooze, _offerSnoozeUntil))
        .catchError((_) => false);
  }

  void _fullscreenEnded() {
    _showing = false;
    _lastFullscreenEnd = DateTime.now();
  }

  // -------------------------------------------------------------- app open

  void _loadAppOpen() {
    if (!_canRequest) return;
    if (_appOpen != null || _loadingAppOpen) return;
    _loadingAppOpen = true;
    try {
      AppOpenAd.load(
        adUnitId: kAppOpenUnitId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _appOpen = ad;
            _appOpenLoadedAt = DateTime.now();
            _loadingAppOpen = false;
          },
          onAdFailedToLoad: (error) {
            _loadingAppOpen = false;
          },
        ),
      );
    } catch (_) {
      _loadingAppOpen = false;
    }
  }

  /// An app open ad is good for 4 hours after it loaded.
  bool get _appOpenFresh {
    final at = _appOpenLoadedAt;
    return _appOpen != null &&
        at != null &&
        DateTime.now().difference(at) < const Duration(hours: 4);
  }

  /// Tries to show the app open ad now. Does nothing while another full
  /// screen ad is up, while the 30 minute reward runs, or when no fresh ad
  /// is ready (it then loads one for next time).
  bool _showAppOpenNow() {
    if (adFree || _showing || _justOpenedFromNotification) return false;
    if (DateTime.now().difference(_lastFullscreenEnd) < _gap) return false;
    // Not again within kAppOpenGap of the last app open ad.
    if (DateTime.now().difference(_lastAppOpenShown) < kAppOpenGap) {
      return false;
    }
    if (!_appOpenFresh) {
      _appOpen?.dispose();
      _appOpen = null;
      _loadAppOpen();
      return false;
    }
    final ad = _appOpen!;
    _appOpen = null;
    _showing = true;
    _lastAppOpenShown = DateTime.now();
    SharedPreferences.getInstance()
        .then((p) =>
            p.setInt(_kLastAppOpen, _lastAppOpenShown.millisecondsSinceEpoch))
        .catchError((_) => false);
    ad.fullScreenContentCallback = _guarded<AppOpenAd>(ad, (_) {
      _fullscreenEnded();
      _loadAppOpen();
    });
    try {
      ad.show();
    } catch (_) {
      _fullscreenEnded();
      return false;
    }
    return true;
  }

  /// Right after the splash screen, once per launch. The ads library starts a
  /// moment after the app, so this waits a few seconds for the ad to arrive.
  Future<void> showAppOpenOnLaunch() async {
    if (_appOpenShownOnLaunch) return;
    _appOpenShownOnLaunch = true;
    try {
      await init().timeout(const Duration(seconds: 8), onTimeout: () {});
      _loadAppOpen();
      for (var i = 0; i < 24 && !_appOpenFresh && _loadingAppOpen; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      _showAppOpenNow();
    } catch (_) {}
  }

  /// Call from the app lifecycle: when the person leaves the app and comes
  /// back (not after a full screen ad, which also pauses the app).
  void onAppLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left == null) return;
      final now = DateTime.now();
      final away = now.difference(left);
      final sinceAd = now.difference(_lastFullscreenEnd);
      if (_showing ||
          away < kAppOpenAwayMin ||
          sinceAd < const Duration(seconds: 3)) {
        return;
      }
      // The tap on a notification can arrive just after the app resumes, so
      // wait a moment before deciding.
      Future<void>.delayed(
          const Duration(milliseconds: 700), _showAppOpenNow);
    }
  }

  // -------------------------------------------------------------- rewarded

  void _loadRewarded() {
    if (!_canRequest) return;
    if (_rewarded != null || _loadingRewarded) return;
    _loadingRewarded = true;
    try {
      RewardedAd.load(
        adUnitId: kRewardedUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewarded = ad;
            _loadingRewarded = false;
          },
          onAdFailedToLoad: (error) {
            _loadingRewarded = false;
          },
        ),
      );
    } catch (_) {
      _loadingRewarded = false;
    }
  }

  /// Shows the video the person chose to watch. Returns true only when they
  /// watched it to the end; the 30 minutes without ads then start.
  Future<bool> watchForAdFree() async {
    if (_showing) return false;
    try {
      await init().timeout(const Duration(seconds: 5), onTimeout: () {});
    } catch (_) {}
    if (_rewarded == null) _loadRewarded();
    // Give a video that is still loading a few seconds to arrive.
    for (var i = 0; i < 24 && _rewarded == null && _loadingRewarded; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    final ad = _rewarded;
    if (ad == null) return false;

    _rewarded = null;
    _showing = true;
    var earned = false;
    final closed = Completer<void>();
    ad.fullScreenContentCallback = _guarded<RewardedAd>(ad, (_) {
      if (!closed.isCompleted) closed.complete();
    });
    try {
      await ad.show(onUserEarnedReward: (_, __) => earned = true);
      await closed.future.timeout(const Duration(minutes: 3), onTimeout: () {});
    } catch (_) {}
    _fullscreenEnded();
    _loadRewarded();
    if (earned) await _grantAdFree();
    return earned;
  }

  Future<void> _grantAdFree() async {
    // Watching again while a reward runs adds to the time left.
    final start = _rewardRunning ? _adFreeUntil : _now();
    _adFreeUntil = start + kAdFreeFor.inMilliseconds;
    _scheduleEnd();
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(_kAdFreeUntil, _adFreeUntil);
    } catch (_) {}
  }

  /// Tells the banners when the reward is over so they come back.
  void _scheduleEnd() {
    _adFreeTimer?.cancel();
    if (!_rewardRunning) return;
    _adFreeTimer = Timer(
      Duration(milliseconds: _adFreeUntil - _now() + 500),
      notifyListeners,
    );
  }
}

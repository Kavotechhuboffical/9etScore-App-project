import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ads_config.dart';

/// Starts the ads SDK once, shows the rewarded video, and keeps the
/// "no ads for 30 minutes" reward. Listen to it to hide ads while the
/// reward runs.
class AdService extends ChangeNotifier {
  AdService._();
  static final AdService instance = AdService._();

  static const _kAdFreeUntil = 'ad_free_until';

  Future<void>? _initFuture;

  RewardedAd? _rewarded;
  bool _loadingRewarded = false;
  bool _showing = false;

  int _adFreeUntil = 0;
  Timer? _adFreeTimer;

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  /// True while the reward is running: banners stay hidden.
  bool get adFree => _now() < _adFreeUntil;

  /// Minutes left on the reward, rounded up (0 when none is running).
  int get adFreeMinutesLeft =>
      adFree ? ((_adFreeUntil - _now()) / 60000).ceil() : 0;

  /// Reads a reward that was still running when the app closed.
  /// Called from main() before the first screen.
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _adFreeUntil = p.getInt(_kAdFreeUntil) ?? 0;
      _scheduleEnd();
    } catch (_) {}
  }

  /// Safe to call many times; the SDK starts only once.
  Future<void> init() => _initFuture ??= _start();

  Future<void> _start() async {
    try {
      // Let the app finish opening first, so the ads library never starts
      // at the same moment as the app itself.
      await Future<void>.delayed(const Duration(seconds: 3));
      await MobileAds.instance.initialize();
      _loadRewarded();
    } catch (e) {
      debugPrint('Ads could not start: $e');
    }
  }

  // -------------------------------------------------------------- rewarded

  void _loadRewarded() {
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
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
    );
    try {
      await ad.show(onUserEarnedReward: (_, __) => earned = true);
      await closed.future.timeout(const Duration(minutes: 3), onTimeout: () {});
    } catch (_) {}
    _showing = false;
    _loadRewarded();
    if (earned) await _grantAdFree();
    return earned;
  }

  Future<void> _grantAdFree() async {
    // Watching again while a reward runs adds to the time left.
    final start = adFree ? _adFreeUntil : _now();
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
    if (!adFree) return;
    _adFreeTimer = Timer(
      Duration(milliseconds: _adFreeUntil - _now() + 500),
      notifyListeners,
    );
  }
}

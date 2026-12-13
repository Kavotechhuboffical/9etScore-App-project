/// Ad settings. The real AdMob IDs of 9etScore live here.
///
/// Real ads are OFF by default: builds show Google's test ads, which are safe
/// to tap. Never tap your own real ads: AdMob can ban the account.
/// The workflow's "live_ads" box turns real ads on for the build you publish
/// (it passes --dart-define=TEST_ADS=false).
const bool kTestAds = bool.fromEnvironment('TEST_ADS', defaultValue: true);

/// AdMob app ID (also written into the Android manifest by tool/setup_ads.py).
const String kAdmobAppId = 'ca-app-pub-1639107082881113~6757948526';

// Real ad units.
const String _bannerLive = 'ca-app-pub-1639107082881113/1505621847';
// Full screen ads: app open (after splash and when coming back to the app)
// and interstitial (every 4th screen).
const String kAppOpenLive = 'ca-app-pub-1639107082881113/8183865787';
const String kInterstitialLive = 'ca-app-pub-1639107082881113/6206062992';
// "Watch a short video, no ads for a while" (Settings and the ad label).
const String _rewardedLive = 'ca-app-pub-1639107082881113/7633201444';

// Google's official test ad units.
const String _bannerTest = 'ca-app-pub-3940256099942544/6300978111';
const String _rewardedTest = 'ca-app-pub-3940256099942544/5224354917';
const String _appOpenTest = 'ca-app-pub-3940256099942544/9257395921';
const String _interstitialTest = 'ca-app-pub-3940256099942544/1033173712';

String get kBannerUnitId => kTestAds ? _bannerTest : _bannerLive;

String get kAppOpenUnitId => kTestAds ? _appOpenTest : kAppOpenLive;

String get kInterstitialUnitId =>
    kTestAds ? _interstitialTest : kInterstitialLive;

/// An interstitial shows on every Nth screen the person opens.
const int kInterstitialEvery = 4;

/// At least this long between two full screen ads (interstitial or app open).
const Duration kInterstitialGap = Duration(seconds: 60);

/// The app open ad shows at most once in this long, however often the app is
/// opened or left (the person is not hit by it again and again).
const Duration kAppOpenGap = Duration(minutes: 30);

/// Coming back to the app only counts as "opening it again" after being away
/// this long. A quick look at a message or another app shows no ad.
const Duration kAppOpenAwayMin = Duration(minutes: 5);

/// No interstitials until the app has been installed this long, so a new
/// person can look around first.
const Duration kNoInterstitialAfterInstall = Duration(minutes: 10);

/// A full screen ad that has not opened after this long is skipped.
const Duration kAdOpenTimeout = Duration(seconds: 5);

/// A full screen ad that opened but still shows nothing after this long
/// (a black screen) is closed, so the person is never stuck.
const Duration kAdBlankTimeout = Duration(seconds: 8);

/// A loaded interstitial older than this is thrown away and loaded again.
const Duration kAdMaxAge = Duration(hours: 1);

String get kRewardedUnitId => kTestAds ? _rewardedTest : _rewardedLive;

/// How long ads stay away after a rewarded video is watched to the end.
const Duration kAdFreeFor = Duration(minutes: 30);

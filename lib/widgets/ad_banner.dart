import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../ads/ad_service.dart';
import '../ads/ads_config.dart';
import '../theme.dart';
import 'reward_dialog.dart';

/// AdMob banner. Takes no space until an ad has loaded, and nothing is shown
/// when loading fails (no empty box, no error text).
///  * [large]: the 300 x 250 rectangle used in empty spaces.
///  * [label]: small "ADVERTISEMENT" line above the ad (only while it shows),
///    with a "Remove ads" link that opens the 30 minute reward.
/// Hidden while the "no ads for 30 minutes" reward runs; comes back after.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key, this.large = false, this.label = false});

  final bool large;
  final bool label;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  bool _failed = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    AdService.instance.addListener(_onAdFreeChanged);
    if (!AdService.instance.adFree) _load();
  }

  /// The reward started (drop the ad) or ended (load one).
  void _onAdFreeChanged() {
    if (!mounted) return;
    if (AdService.instance.adFree) {
      final old = _ad;
      setState(() {
        _ad = null;
        _loaded = false;
      });
      // Free the ad after the frame that stops showing it.
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    } else if (_ad == null) {
      setState(() => _failed = false);
      _load();
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      await AdService.instance.init();
      if (!mounted || AdService.instance.adFree) return;
      if (!AdService.instance.canRequestAds) return;
      final ad = BannerAd(
        adUnitId: kBannerUnitId,
        size: widget.large ? AdSize.mediumRectangle : AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!mounted) {
              ad.dispose();
              return;
            }
            setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, error) {
            ad.dispose();
            if (mounted) {
              setState(() {
                _ad = null;
                _failed = true;
              });
            }
          },
        ),
      );
      _ad = ad;
      await ad.load();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    AdService.instance.removeListener(_onAdFreeChanged);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    Widget content = const SizedBox(width: double.infinity);
    if (_loaded && !_failed && ad != null && !AdService.instance.adFree) {
      final w = widget.large ? 300.0 : 320.0;
      final h = widget.large ? 250.0 : 50.0;
      content = Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.label)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: w,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('ADVERTISEMENT',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.9,
                                color: C.muted)),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => showRewardDialog(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text('Remove ads',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: C.primary)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            SizedBox(
              width: w,
              height: h,
              child: AdWidget(ad: ad),
            ),
          ],
        ),
      );
    }
    // The gap opens smoothly when the ad arrives.
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: content,
    );
  }
}

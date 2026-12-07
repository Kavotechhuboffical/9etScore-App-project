import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../ads/ad_service.dart';
import '../ads/ads_config.dart';
import '../theme.dart';

/// AdMob banner. Takes no space until an ad has loaded, and nothing is shown
/// when loading fails (no empty box, no error text).
///  * [large]: the 300 x 250 rectangle used in empty spaces.
///  * [label]: small "ADVERTISEMENT" line above the ad (only while it shows).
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await AdService.instance.init();
      if (!mounted) return;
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
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    Widget content = const SizedBox(width: double.infinity);
    if (_loaded && !_failed && ad != null) {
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
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('ADVERTISEMENT',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                          color: C.muted)),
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

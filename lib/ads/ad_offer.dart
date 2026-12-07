import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'ad_service.dart';
import 'ads_config.dart';

/// The app's navigator, so the offer can open from anywhere (for example right
/// after a full screen ad closes, when no widget context is at hand).
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

bool _open = false;

/// Bottom sheet: "Watch one short video, get 30 minutes with no ads".
/// Opened by [AdService] at a calm moment (after a full screen ad). Does
/// nothing while an ad-free period is still running, even with 1 second left.
/// Returns true when the video was watched and the reward started.
Future<bool> showAdFreeOffer() async {
  final context = appNavigatorKey.currentContext;
  if (context == null || _open || AdService.instance.adFree) return false;
  _open = true;
  try {
    final earned = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: C.surface,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _OfferSheet(),
    );
    if (earned != true) AdService.instance.offerDeclined();
    return earned ?? false;
  } finally {
    _open = false;
  }
}

class _OfferSheet extends StatefulWidget {
  const _OfferSheet();

  @override
  State<_OfferSheet> createState() => _OfferSheetState();
}

class _OfferSheetState extends State<_OfferSheet> {
  bool _busy = false;

  int get _minutes => kAdFreeFor.inMinutes;

  Future<void> _watch() async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await AdService.instance.watchForAdFree();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text('Enjoy 9etScore with no ads for $_minutes minutes.')));
      return;
    }
    setState(() => _busy = false);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text(
              'The video is not ready yet, or it was closed early. Please try again.')));
  }

  Widget _perk(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(Icons.check_circle, size: 20, color: C.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: TextStyle(fontSize: 14.5, color: C.ink)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: C.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: C.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.border),
                ),
                child: Icon(Icons.workspace_premium_rounded,
                    size: 26, color: C.primary),
              ),
              const SizedBox(height: 16),
              Text('Enjoy 9etScore with no ads',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: C.ink)),
              const SizedBox(height: 6),
              Text(
                'Watch one short video and get $_minutes minutes of uninterrupted scores and highlights.',
                style: TextStyle(fontSize: 14, height: 1.4, color: C.muted),
              ),
              const SizedBox(height: 18),
              _perk('No banner or full-screen ads'),
              _perk('Starts right after the video'),
              _perk('Free, and you can repeat it anytime'),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _watch,
                  style: FilledButton.styleFrom(
                    backgroundColor: C.primary,
                    foregroundColor: C.onPrimary,
                    shape: const StadiumBorder(),
                  ),
                  child: _busy
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: C.onPrimary),
                        )
                      : Text('Watch video · $_minutes min ad-free',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed:
                      _busy ? null : () => Navigator.of(context).pop(false),
                  child: Text('Not now',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: C.muted)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ads/ad_service.dart';
import '../ads/ads_config.dart';
import '../config.dart';
import '../screens/web_page_screen.dart';
import '../theme.dart';

/// Full screen "Watch one short video, no ads for 30 minutes" page.
/// Returns true when the video was watched to the end and the reward started.
/// It is a dialog route (not a page route), so it does not count as a screen
/// for the every-4th-screen ad.
Future<bool> showAdFreePage(BuildContext context) async {
  final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  final earned = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration:
        reduce ? Duration.zero : const Duration(milliseconds: 380),
    pageBuilder: (_, __, ___) => const _AdFreePage(),
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
                  begin: const Offset(0, 0.05), end: Offset.zero)
              .animate(curved),
          child: child,
        ),
      );
    },
  );
  return earned ?? false;
}

class _AdFreePage extends StatefulWidget {
  const _AdFreePage();

  @override
  State<_AdFreePage> createState() => _AdFreePageState();
}

class _AdFreePageState extends State<_AdFreePage> {
  late final _terms = TapGestureRecognizer()
    ..onTap = () => _openPage('Terms of Use', termsUrl);
  late final _privacy = TapGestureRecognizer()
    ..onTap = () => _openPage('Privacy Policy', privacyPolicyUrl);

  TextSpan _link(String text, TapGestureRecognizer tap) => TextSpan(
      text: text,
      recognizer: tap,
      style: TextStyle(
          color: C.primary,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.underline));

  // Opened as a dialog, so reading it never counts towards a full-screen ad.
  void _openPage(String title, String url) {
    showGeneralDialog<void>(
      context: context,
      pageBuilder: (_, __, ___) => WebPageScreen(title: title, url: url),
    );
  }

  bool _busy = false;

  int get _minutes => kAdFreeFor.inMinutes;

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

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

  Widget _tick(String text) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: C.border)),
        child: Row(children: [
          Icon(Icons.check_circle, size: 22, color: C.primary),
          const SizedBox(width: 12),
          Expanded(
              child: Text(text, style: TextStyle(fontSize: 16, color: C.ink))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset('assets/icon/icon.png',
                              width: 32, height: 32),
                        ),
                        const SizedBox(width: 10),
                        Text('9etScore',
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: C.ink)),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(context).pop(false),
                          icon: Icon(Icons.close, color: C.ink),
                        ),
                      ]),
                      const SizedBox(height: 48),
                      Text('Go ad free',
                          style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: C.ink)),
                      const SizedBox(height: 14),
                      Text('Watch one video. Get $_minutes minutes.',
                          style: TextStyle(fontSize: 16, color: C.ink)),
                      const SizedBox(height: 32),
                      _tick('No banners'),
                      _tick('No full screen ads'),
                      _tick('No payment'),
                      const Spacer(),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _busy ? null : _watch,
                        style: FilledButton.styleFrom(
                          backgroundColor: C.primary,
                          foregroundColor: C.onPrimary,
                          minimumSize: const Size.fromHeight(56),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(_busy ? 'Loading…' : 'Watch ad',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(height: 18),
                      Text.rich(
                        TextSpan(
                          style: TextStyle(
                              fontSize: 13, height: 1.4, color: C.muted),
                          children: [
                            const TextSpan(
                                text:
                                    'By continuing, you confirm you are 18 or older and agree to our '),
                            _link('Terms', _terms),
                            const TextSpan(text: ' and '),
                            _link('Privacy Policy', _privacy),
                            const TextSpan(text: '.'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

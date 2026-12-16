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

  final _pager = PageController(viewportFraction: 0.9);
  int _page = 0;
  bool _busy = false;

  int get _minutes => kAdFreeFor.inMinutes;

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    _pager.dispose();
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

  Widget _check(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(Icons.check_circle, size: 22, color: C.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 16.5,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      color: C.ink)),
            ),
          ],
        ),
      );

  Widget _card(String heading, List<String> items) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: C.border, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(heading,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: C.ink)),
            const SizedBox(height: 18),
            for (final t in items) _check(t),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 58,
              child: FilledButton(
                onPressed: _busy ? null : _watch,
                style: FilledButton.styleFrom(
                  backgroundColor: C.primary,
                  disabledBackgroundColor: C.primary.withValues(alpha: 0.6),
                  foregroundColor: C.onPrimary,
                  disabledForegroundColor: C.onPrimary,
                  shape: const StadiumBorder(),
                ),
                child: _busy
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.4, color: C.onPrimary),
                          ),
                          const SizedBox(width: 12),
                          const Text('Getting the video',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                        ],
                      )
                    : const Text('Watch ad',
                        style:
                            TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Reading the theme also rebuilds this page when the theme changes.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final running = AdService.instance.adFree;
    final sub = running
        ? 'You have ${AdService.instance.adFreeMinutesLeft} minutes left. Watch one more short video to add $_minutes more.'
        : 'Watch one short video and get $_minutes minutes of scores and highlights with no interruptions.';
    return PopScope(
      canPop: !_busy,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle(dark: dark),
        child: Scaffold(
          backgroundColor: C.bg,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 20, 0),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset('assets/icon/icon.png',
                            width: 38, height: 38),
                      ),
                      const SizedBox(width: 10),
                      Text('9etScore',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: C.ink)),
                      const Spacer(),
                      Material(
                        color: C.surface,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _busy
                              ? null
                              : () => Navigator.of(context).pop(false),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(Icons.close_rounded,
                                size: 24, color: C.ink),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(minHeight: box.maxHeight),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 26),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 26),
                              child: Text('Enjoy Ads free',
                                  style: TextStyle(
                                      fontSize: 38,
                                      height: 1.08,
                                      fontWeight: FontWeight.w800,
                                      color: C.ink)),
                            ),
                            const SizedBox(height: 12),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 26),
                              child: Text(sub,
                                  style: TextStyle(
                                      fontSize: 16,
                                      height: 1.4,
                                      color: C.muted)),
                            ),
                            const SizedBox(height: 26),
                            SizedBox(
                              height: 350,
                              child: PageView(
                                controller: _pager,
                                physics: _busy
                                    ? const NeverScrollableScrollPhysics()
                                    : const BouncingScrollPhysics(),
                                onPageChanged: (i) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _page = i);
                                },
                                children: [
                                  _card('Pure scores, no breaks', const [
                                    'No banner or full-screen ads',
                                    'Starts right after the video',
                                    'Free, and you can repeat it anytime',
                                  ]),
                                  _card('How it works', [
                                    'Watch one short video to the end',
                                    'Enjoy 9etScore with no ads',
                                    'Come back for more whenever you like',
                                  ]),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                for (var i = 0; i < 2; i++)
                                  AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 200),
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                    width: i == _page ? 20 : 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: i == _page
                                          ? C.primary
                                          : C.border,
                                      borderRadius:
                                          BorderRadius.circular(4),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 28),
                              child: Text.rich(
                                TextSpan(children: [
                                  const TextSpan(
                                      text:
                                          'By continuing, you confirm that you are at least 18 years old and agree to the '),
                                  _link('Terms of Use', _terms),
                                  const TextSpan(text: ' and '),
                                  _link('Privacy Policy', _privacy),
                                  const TextSpan(
                                      text:
                                          '. Watch the video to the end to start. Restrictions apply.'),
                                ]),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color: C.muted),
                              ),
                            ),
                            const SizedBox(height: 22),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

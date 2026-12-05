import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../highlights.dart';
import '../theme.dart';
import '../widgets/skeleton.dart';

/// Plays a highlight inside the app (the clip's own player page in a web view).
class HighlightPlayerScreen extends StatefulWidget {
  final Highlight item;
  const HighlightPlayerScreen(this.item, {super.key});

  @override
  State<HighlightPlayerScreen> createState() => _HighlightPlayerScreenState();
}

class _HighlightPlayerScreenState extends State<HighlightPlayerScreen> {
  final GlobalKey _webKey = GlobalKey();
  late final WebViewController _web;
  int _clip = 0;
  bool _loading = true;
  bool _failed = false;
  bool _wide = false;
  String _requested = '';

  List<HighlightVideo> get _videos => widget.item.videos;

  /// The page to show: the chosen clip, or the match page if the feed had none.
  String get _address =>
      _videos.isNotEmpty ? _videos[_clip].src : widget.item.url;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (e) {
            if ((e.isForMainFrame ?? true) && mounted) {
              setState(() {
                _loading = false;
                _failed = true;
              });
            }
          },
          onNavigationRequest: (r) {
            // Ads and links that leave the player open in the browser instead.
            final host = Uri.tryParse(r.url)?.host ?? '';
            final ours = r.url == _requested || host.endsWith('scorebat.com');
            if (r.isMainFrame && host.isNotEmpty && !ours) {
              launchUrl(Uri.parse(r.url), mode: LaunchMode.externalApplication);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    _requested = _address;
    _web.loadRequest(Uri.parse(_requested));
  }

  @override
  void dispose() {
    if (_wide) _restoreScreen();
    super.dispose();
  }

  void _loadClip() {
    _requested = _address;
    setState(() {
      _loading = true;
      _failed = false;
    });
    _web.loadRequest(Uri.parse(_requested));
  }

  void _pickClip(int i) {
    if (i == _clip) return;
    _clip = i;
    _loadClip();
  }

  void _enterWide() {
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    setState(() => _wide = true);
  }

  void _restoreScreen() {
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  void _exitWide() {
    _restoreScreen();
    setState(() => _wide = false);
  }

  Widget _player() {
    return Stack(
      children: [
        Positioned.fill(child: WebViewWidget(key: _webKey, controller: _web)),
        if (_loading && !_failed)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                color: Colors.black,
                child: const Pulse(
                  child: Center(
                    child: Icon(Icons.play_circle_outline,
                        size: 56, color: Colors.white38),
                  ),
                ),
              ),
            ),
          ),
        if (_failed)
          Positioned.fill(
            child: Container(
              color: C.surface,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off, size: 36, color: C.muted),
                  const SizedBox(height: 10),
                  Text('Could not load this video.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C.ink)),
                  const SizedBox(height: 10),
                  FilledButton(
                      onPressed: _loadClip, child: const Text('Try again')),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return PopScope(
      canPop: !_wide,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _wide) _exitWide();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle(dark: C.dark),
        child: _wide
            ? Scaffold(
                backgroundColor: Colors.black,
                body: Stack(
                  children: [
                    Positioned.fill(child: _player()),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: SafeArea(
                        child: IconButton(
                          tooltip: 'Exit full screen',
                          onPressed: _exitWide,
                          icon: const Icon(Icons.fullscreen_exit,
                              color: Colors.white),
                          style: IconButton.styleFrom(
                              backgroundColor: Colors.black54),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Scaffold(
                backgroundColor: C.bg,
                body: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Back',
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: Icon(Icons.arrow_back, color: C.ink),
                            ),
                            Expanded(
                              child: Text(item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: C.muted)),
                            ),
                            IconButton(
                              tooltip: 'Full screen',
                              onPressed: _enterWide,
                              icon: Icon(Icons.fullscreen, color: C.ink),
                            ),
                            IconButton(
                              tooltip: 'Open in browser',
                              onPressed: () => launchUrl(Uri.parse(item.url),
                                  mode: LaunchMode.externalApplication),
                              icon: Icon(Icons.open_in_new, color: C.ink),
                            ),
                          ],
                        ),
                      ),
                      AspectRatio(aspectRatio: 16 / 9, child: _player()),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                        child: Text(item.title,
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: C.ink)),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          [
                            if (item.country.isNotEmpty) item.country,
                            item.ago(),
                          ].join(' · '),
                          style: TextStyle(fontSize: 13, color: C.muted),
                        ),
                      ),
                      if (_videos.length > 1) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                              for (var i = 0; i < _videos.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: GestureDetector(
                                    onTap: () => _pickClip(i),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: i == _clip
                                            ? C.primarySoft
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                            color: i == _clip
                                                ? C.primary
                                                : C.border),
                                      ),
                                      child: Text(_videos[i].title,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: i == _clip
                                                ? C.primary
                                                : C.ink,
                                          )),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

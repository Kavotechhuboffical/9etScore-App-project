import '../widgets/ad_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../highlights.dart';
import '../theme.dart';
import '../widgets/skeleton.dart';

/// Plays a highlight inside the app. Nothing here ever opens another app or
/// the browser: every page the player goes to (including YouTube) loads in
/// this same view, and links to other apps are ignored.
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

  /// True when the player moved on to another site (for example YouTube): the
  /// page then gets the whole screen instead of the small video box.
  bool _tall = false;

  /// YouTube videos already shown in the small embedded player. If YouTube
  /// refuses to embed one, the full page then opens here (still in the app).
  final Set<String> _embedded = {};

  List<HighlightVideo> get _videos => widget.item.videos;

  /// The page to show: the chosen clip, or the match page if the feed had none.
  String get _address =>
      _videos.isNotEmpty ? _videos[_clip].src : widget.item.url;

  static bool _isVideoId(String s) => RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(s);

  /// The video id inside a YouTube address, or null if it is not one.
  static String? _youtubeId(String url) {
    final u = Uri.tryParse(url);
    if (u == null) return null;
    final host = u.host.toLowerCase();
    final parts = u.pathSegments;
    if (host == 'youtu.be') {
      return parts.isNotEmpty && _isVideoId(parts.first) ? parts.first : null;
    }
    if (host.endsWith('youtube.com') || host.endsWith('youtube-nocookie.com')) {
      final v = u.queryParameters['v'];
      if (v != null && _isVideoId(v)) return v;
      if (parts.length >= 2 &&
          (parts[0] == 'embed' || parts[0] == 'shorts' || parts[0] == 'live') &&
          _isVideoId(parts[1])) {
        return parts[1];
      }
    }
    return null;
  }

  /// Plays a YouTube video in YouTube's own small player, inside this view.
  void _playYoutube(String id) {
    setState(() {
      _loading = true;
      _failed = false;
      _tall = false;
    });
    final html = '''<!doctype html><html><head>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>html,body{margin:0;height:100%;background:#000}
iframe{position:absolute;top:0;left:0;width:100%;height:100%;border:0}</style>
</head><body><iframe
src="https://www.youtube-nocookie.com/embed/$id?autoplay=1&playsinline=1&rel=0&fs=0"
allow="autoplay; encrypted-media; picture-in-picture"></iframe></body></html>''';
    _web.loadHtmlString(html, baseUrl: 'https://www.scorebat.com/');
  }

  static bool _isPlayerSite(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    return host.isEmpty || host.endsWith('scorebat.com');
  }

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (url) {
            if (!mounted) return;
            setState(() {
              _loading = false;
              _tall = !_isPlayerSite(url);
            });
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
            // "Play on YouTube": play that video right here instead.
            final id = r.isMainFrame ? _youtubeId(r.url) : null;
            if (id != null && !_embedded.contains(id)) {
              _embedded.add(id);
              _playYoutube(id);
              return NavigationDecision.prevent;
            }
            final scheme = Uri.tryParse(r.url)?.scheme ?? '';
            final isWeb = scheme == 'http' || scheme == 'https';
            // Links that would open another app (youtube://, intent:// ...)
            // are ignored, so the person is never taken out of the app.
            if (r.isMainFrame && !isWeb && scheme != 'about') {
              return NavigationDecision.prevent;
            }
            if (r.isMainFrame && isWeb && mounted) {
              setState(() => _tall = !_isPlayerSite(r.url));
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    _web.loadRequest(Uri.parse(_address));
  }

  @override
  void dispose() {
    if (_wide) _restoreScreen();
    super.dispose();
  }

  void _loadClip() {
    _embedded.clear();
    setState(() {
      _loading = true;
      _failed = false;
      _tall = false;
    });
    _web.loadRequest(Uri.parse(_address));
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

  /// Back: leave full screen first, then go back inside the player, then
  /// close the player.
  Future<void> _back() async {
    if (_wide) {
      _exitWide();
      return;
    }
    if (await _web.canGoBack()) {
      await _web.goBack();
      return;
    }
    if (mounted) Navigator.of(context).pop();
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
                  Text(busyMessage,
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

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: _back,
            icon: Icon(Icons.arrow_back, color: C.ink),
          ),
          Expanded(
            child: Text(widget.item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600, color: C.muted)),
          ),
          IconButton(
            tooltip: 'Full screen',
            onPressed: _enterWide,
            icon: Icon(Icons.fullscreen, color: C.ink),
          ),
        ],
      ),
    );
  }

  Widget _clipChips() {
    return SizedBox(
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
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == _clip ? C.primarySoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: i == _clip ? C.primary : C.border),
                  ),
                  child: Text(_videos[i].title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: i == _clip ? C.primary : C.ink,
                      )),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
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
                      _topBar(),
                      if (_tall)
                        Expanded(child: _player())
                      else ...[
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
                          _clipChips(),
                        ],
                        // Banner in the empty space under the video.
                        const Expanded(
                          child: SingleChildScrollView(
                            child: Center(child: AdBanner(large: true)),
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

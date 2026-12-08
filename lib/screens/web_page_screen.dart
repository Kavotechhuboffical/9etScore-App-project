import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../theme.dart';

/// Shows one page of the 9etScore website (Privacy policy, Terms) INSIDE the
/// app. It never opens the browser or another app: only pages on the same site
/// load here, and every other link (email, WhatsApp, other websites) is ignored.
class WebPageScreen extends StatefulWidget {
  final String title;
  final String url;
  const WebPageScreen({super.key, required this.title, required this.url});

  @override
  State<WebPageScreen> createState() => _WebPageScreenState();
}

class _WebPageScreenState extends State<WebPageScreen> {
  late final WebViewController _web;
  late final String _host;
  int _progress = 0;
  bool _failed = false;

  /// The site shows a plain version (no menu, no footer) when it is opened
  /// with app=1, in the same light or dark look as the app.
  String get _address {
    final u = Uri.parse(widget.url);
    return u.replace(queryParameters: {
      ...u.queryParameters,
      'app': '1',
      'theme': C.dark ? 'dark' : 'light',
    }).toString();
  }

  @override
  void initState() {
    super.initState();
    _host = Uri.parse(widget.url).host;
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(C.bg)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _failed = false);
        },
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame != false && mounted) {
            setState(() => _failed = true);
          }
        },
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          final ok = u != null &&
              (u.scheme == 'https' || u.scheme == 'http') &&
              u.host == _host;
          return ok ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
      ))
      ..loadRequest(Uri.parse(_address));
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _retry() {
    setState(() {
      _failed = false;
      _progress = 0;
    });
    _web.loadRequest(Uri.parse(_address));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle(dark: C.dark),
        child: Scaffold(
          backgroundColor: C.bg,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: _back,
                        icon: Icon(Icons.arrow_back, color: C.ink),
                      ),
                      Text(widget.title,
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                    ],
                  ),
                ),
                SizedBox(
                  height: 2,
                  child: _progress < 100 && !_failed
                      ? LinearProgressIndicator(
                          value: _progress == 0 ? null : _progress / 100,
                          minHeight: 2,
                          color: C.primary,
                          backgroundColor: Colors.transparent)
                      : null,
                ),
                Expanded(
                  child: _failed
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(busyMessage,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 16,
                                        height: 1.4,
                                        color: C.ink)),
                                const SizedBox(height: 16),
                                FilledButton(
                                    onPressed: _retry,
                                    child: const Text('Try again')),
                              ],
                            ),
                          ),
                        )
                      : WebViewWidget(controller: _web),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

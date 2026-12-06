import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../config.dart';
import '../news.dart';
import '../theme.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';

/// Reads a news story inside the app. Pages stay in this view, and links that
/// would open another app are ignored, so the person is never sent outside.
class ArticleScreen extends StatefulWidget {
  final NewsItem item;
  const ArticleScreen(this.item, {super.key});

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  late final WebViewController _web;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(C.bg)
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
            final scheme = Uri.tryParse(r.url)?.scheme ?? '';
            final isWeb = scheme == 'http' || scheme == 'https';
            if (r.isMainFrame && !isWeb && scheme != 'about') {
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    _open();
  }

  void _open() {
    setState(() {
      _loading = true;
      _failed = false;
    });
    _web.loadRequest(Uri.parse(widget.item.link));
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: _back,
                      icon: Icon(Icons.arrow_back, color: C.ink),
                    ),
                    Expanded(
                      child: Text(widget.item.headline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _failed
                    ? ErrorView(busyMessage, onRetry: _open)
                    : Stack(
                        children: [
                          Positioned.fill(child: WebViewWidget(controller: _web)),
                          if (_loading)
                            const Positioned.fill(
                              child: IgnorePointer(child: NewsSkeleton()),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

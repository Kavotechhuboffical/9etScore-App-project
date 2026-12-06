import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// A simple page with a title and some text. Used as a placeholder for the
/// Privacy policy and Terms until the real pages are ready, and for About.
class InfoPage extends StatelessWidget {
  final String title;
  final String message;
  final Widget? header;
  const InfoPage(
      {super.key, required this.title, required this.message, this.header});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back, color: C.ink),
                    ),
                    Text(title,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: C.ink)),
                  ],
                ),
              ),
              if (header != null) header!,
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Text(message,
                    style: TextStyle(fontSize: 15, height: 1.5, color: C.muted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

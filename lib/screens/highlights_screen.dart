import 'package:flutter/material.dart';

import '../theme.dart';

/// Placeholder. The paged highlights feed is built in a later step.
class HighlightsScreen extends StatelessWidget {
  const HighlightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('Highlights coming soon',
          style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
    );
  }
}

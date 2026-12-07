import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pull to refresh with a light tap when the refresh starts.
class HapticRefresh extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  const HapticRefresh({super.key, required this.onRefresh, required this.child});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () {
        HapticFeedback.lightImpact();
        return onRefresh();
      },
      child: child,
    );
  }
}

import 'package:flutter/widgets.dart';

/// ads_off build: shows nothing and takes no space.
class AdBanner extends StatelessWidget {
  const AdBanner({super.key, this.large = false, this.label = false});

  final bool large;
  final bool label;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

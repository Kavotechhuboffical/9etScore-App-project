import 'package:flutter/material.dart';

import 'competition_screen.dart';

/// The Tables tab: a competition page that opens on its Table. The dropdown
/// switches competition and follows "My picks" from Settings when it is on.
class TablesScreen extends StatelessWidget {
  const TablesScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const CompetitionHost(showBack: false, initialTab: 1);
}

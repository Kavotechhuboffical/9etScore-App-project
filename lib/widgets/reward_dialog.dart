import 'package:flutter/material.dart';

import 'ad_free_page.dart';

/// "Watch a short video, no ads for 30 minutes". Opens the full screen page.
/// Returns true when the video was watched to the end and the reward started.
Future<bool> showRewardDialog(BuildContext context) => showAdFreePage(context);

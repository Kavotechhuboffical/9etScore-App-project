import 'package:flutter/material.dart';

import '../ads/ad_service.dart';
import '../ads/ads_config.dart';
import '../theme.dart';

/// "Watch a short video, no ads for 30 minutes" popup. Returns true when the
/// video was watched to the end and the reward started.
Future<bool> showRewardDialog(BuildContext context) async {
  final earned = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (_) => const _RewardDialog(),
  );
  return earned ?? false;
}

class _RewardDialog extends StatefulWidget {
  const _RewardDialog();

  @override
  State<_RewardDialog> createState() => _RewardDialogState();
}

class _RewardDialogState extends State<_RewardDialog> {
  bool _busy = false;

  int get _minutes => kAdFreeFor.inMinutes;

  Future<void> _watch() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final ok = await AdService.instance.watchForAdFree();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text('Enjoy 9etScore with no ads for $_minutes minutes.')));
      return;
    }
    setState(() => _busy = false);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text(
              'The video is not ready yet, or it was closed early. Please try again.')));
  }

  @override
  Widget build(BuildContext context) {
    final running = AdService.instance.adFree;
    return Dialog(
      backgroundColor: C.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: C.primarySoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(Icons.smart_display_rounded, size: 28, color: C.primary),
            ),
            const SizedBox(height: 14),
            Text(
              'No ads for $_minutes minutes',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: C.ink),
            ),
            const SizedBox(height: 6),
            Text(
              running
                  ? 'You have ${AdService.instance.adFreeMinutesLeft} minutes left. Watch one more short video to add $_minutes more.'
                  : 'Watch one short video and enjoy scores and highlights with no ads for $_minutes minutes.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.4, color: C.muted),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _busy ? null : _watch,
                style: FilledButton.styleFrom(
                  backgroundColor: C.primary,
                  foregroundColor: C.onPrimary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: _busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: C.onPrimary),
                      )
                    : const Icon(Icons.play_arrow_rounded),
                label: Text(_busy ? 'Getting the video' : 'Watch video',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: Text('Not now',
                  style: TextStyle(fontWeight: FontWeight.w600, color: C.muted)),
            ),
          ],
        ),
      ),
    );
  }
}

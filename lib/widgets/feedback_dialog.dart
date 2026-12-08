import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

/// "Send feedback" box. The message goes to the 9etScore Worker; the person
/// never leaves the app. It is a dialog (not a page), so it does not count as
/// a screen for the every-4th-screen ad.
Future<void> showFeedbackDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _FeedbackDialog(),
  );
}

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog();

  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _message = TextEditingController();
  final _contact = TextEditingController();
  bool _sending = false;
  bool _done = false;
  String? _problem;

  @override
  void dispose() {
    _message.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.length < 3) {
      setState(() => _problem = 'Please write your message first.');
      return;
    }
    setState(() {
      _sending = true;
      _problem = null;
    });
    var ok = false;
    try {
      final r = await http
          .post(
            Uri.parse('$notifyBase/feedback'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'message': text,
              'contact': _contact.text.trim(),
              'version': appVersion,
            }),
          )
          .timeout(const Duration(seconds: 15));
      ok = r.statusCode == 200;
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      _done = ok;
      if (!ok) _problem = busyMessage;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return AlertDialog(
        title: const Text('Thank you'),
        content: const Text('We got your message.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Text('Send feedback'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _message,
              enabled: !_sending,
              minLines: 4,
              maxLines: 6,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Tell us what you think',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _contact,
              enabled: !_sending,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Your email (only if you want a reply)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_problem != null) ...[
              const SizedBox(height: 10),
              Text(_problem!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Send'),
        ),
      ],
    );
  }
}

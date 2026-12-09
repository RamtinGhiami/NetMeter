import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/huawei_client.dart';
import 'theme.dart';
import 'widgets.dart';

/// Send a text message from the router's SIM card.
class SmsComposeCard extends StatefulWidget {
  const SmsComposeCard({super.key, required this.engine});
  final Engine engine;

  @override
  State<SmsComposeCard> createState() => _SmsComposeCardState();
}

class _SmsComposeCardState extends State<SmsComposeCard> {
  final _to = TextEditingController();
  final _text = TextEditingController();
  bool _sending = false;
  String? _result;
  bool _ok = false;

  @override
  void dispose() {
    _to.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final phones = _to.text
        .split(RegExp(r'[;,\s]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final text = _text.text.trim();
    if (phones.isEmpty || text.isEmpty) {
      setState(() {
        _ok = false;
        _result = 'Enter a phone number and a message.';
      });
      return;
    }
    if (phones.any((p) => !RegExp(r'^\+?[0-9]{5,15}$').hasMatch(p))) {
      setState(() {
        _ok = false;
        _result = 'A phone number looks wrong. Use digits only, for example 09123456789.';
      });
      return;
    }
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send this message?'),
        content: Text('To: ${phones.join(', ')}\n\n$text\n\nIt is sent from the router\'s SIM card and may cost credit.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Send')),
        ],
      ),
    );
    if (go != true) return;
    setState(() {
      _sending = true;
      _result = null;
    });
    try {
      final r = await widget.engine.sendSms(phones, text);
      if (!mounted) return;
      setState(() {
        _ok = r.ok;
        _result = r.ok
            ? 'Sent to ${r.sent.join(', ')}.'
            : 'Not sent to ${r.failed.isEmpty ? phones.join(', ') : r.failed.join(', ')}${r.failCode.isEmpty ? '' : ' (code ${r.failCode})'}.';
        if (r.ok) _text.clear();
      });
    } on RouterError catch (e) {
      if (mounted) {
        setState(() {
          _ok = false;
          _result = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _ok = false;
          _result = 'Could not send ($e).';
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => InfoCard(
        title: 'Send SMS',
        icon: Icons.send_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _to,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'To (separate several numbers with ;)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _text,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Message'),
            ),
            const SizedBox(height: 10),
            Row(children: [
              FilledButton.icon(
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(_sending ? 'Sending…' : 'Send'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _result ?? '',
                  style: TextStyle(color: _ok ? Palette.accent : Palette.warn, fontSize: 13),
                ),
              ),
            ]),
          ],
        ),
      );
}

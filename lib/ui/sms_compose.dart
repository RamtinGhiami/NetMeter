import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/huawei_client.dart';
import 'i18n.dart';
import 'theme.dart';

/// A button that opens a window to write and send a text message from the router's SIM card.
class SmsComposeButton extends StatelessWidget {
  const SmsComposeButton({super.key, required this.engine});
  final Engine engine;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => showDialog<void>(context: context, builder: (_) => _ComposeDialog(engine: engine)),
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: Text(tr('New message')),
        ),
      );
}

class _ComposeDialog extends StatefulWidget {
  const _ComposeDialog({required this.engine});
  final Engine engine;

  @override
  State<_ComposeDialog> createState() => _ComposeDialogState();
}

class _ComposeDialogState extends State<_ComposeDialog> {
  final _to = TextEditingController();
  final _text = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _to.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final phones = _to.text.split(RegExp(r'[,;،\s]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final text = _text.text.trim();
    if (phones.isEmpty || text.isEmpty) {
      setState(() => _error = tr('Enter a phone number and a message.'));
      return;
    }
    if (phones.any((p) => !RegExp(r'^\+?[0-9]{5,15}$').hasMatch(p))) {
      setState(() => _error = tr('A phone number looks wrong. Use digits only, for example 09123456789.'));
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final r = await widget.engine.sendSms(phones, text);
      if (!mounted) return;
      if (r.ok) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(SnackBar(content: Text('${tr('Sent to')} ${r.sent.join(', ')}')));
        return;
      }
      setState(() => _error = '${tr('Not sent to')} ${r.failed.isEmpty ? phones.join(', ') : r.failed.join(', ')}${r.failCode.isEmpty ? '' : ' (${r.failCode})'}');
    } on RouterError catch (e) {
      if (mounted) setState(() => _error = tr(e.message));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: Palette.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(tr('Send SMS')),
        content: SizedBox(
          width: 340,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: _to,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: tr('To (separate several numbers with a comma)')),
            ),
            const SizedBox(height: 10),
            TextField(controller: _text, minLines: 4, maxLines: 8, decoration: InputDecoration(labelText: tr('Message'))),
            const SizedBox(height: 8),
            Text(tr('It is sent from the router SIM card and may cost credit.'), style: Theme.of(context).textTheme.bodySmall),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: Palette.warn, fontSize: 13)),
            ],
          ]),
        ),
        actions: [
          TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: Text(tr('Cancel'))),
          FilledButton.icon(
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_rounded, size: 18),
            label: Text(_sending ? tr('Sending…') : tr('Send')),
          ),
        ],
      );
}

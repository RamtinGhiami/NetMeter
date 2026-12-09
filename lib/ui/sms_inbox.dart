import 'dart:async';

import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/huawei_client.dart';
import '../core/jalali.dart';
import 'theme.dart';
import 'widgets.dart';

class SmsInboxCard extends StatefulWidget {
  const SmsInboxCard({super.key, required this.engine, this.maxListHeight});
  final Engine engine;

  /// On the home page the list is a short scrollable box; on the SMS page it is null (the page scrolls).
  final double? maxListHeight;

  @override
  State<SmsInboxCard> createState() => _SmsInboxCardState();
}

class _SmsInboxCardState extends State<SmsInboxCard> {
  String? _error;
  bool _loading = false;
  Timer? _retryTimer;

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    _retryTimer?.cancel();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.engine.readSmsInbox();
    } on RouterError catch (e) {
      if (e.kind == 'busy') {
        if (mounted)
          setState(() => _error = 'Modem is busy; retrying shortly.');
        _retryTimer = Timer(const Duration(seconds: 5), () {
          if (mounted) _load();
        });
      } else if (mounted) {
        setState(() => _error = e.message);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(SmsMessage message) {
    final wasRead = widget.engine.isSmsRead(message);
    widget.engine.markSmsRead(message);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Expanded(
              child: Text(
                message.sender.isEmpty ? 'Unknown sender' : message.sender,
              ),
            ),
            if (!wasRead) const StatusPill('Unread', color: Palette.accent),
          ],
        ),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message.date.isNotEmpty) ...[
                  Text(
                    '${jalaliDateTime(message.date)}   (${message.date})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                ],
                SelectableText(
                  message.content.isEmpty ? '(empty message)' : message.content,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _scroll(Widget list) {
    final h = widget.maxListHeight;
    if (h == null) return list;
    return SizedBox(
      height: h,
      child: Scrollbar(child: SingleChildScrollView(child: list)),
    );
  }

  @override
  Widget build(BuildContext context) => InfoCard(
    title: 'SMS inbox',
    icon: Icons.sms_outlined,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Mark all as read (in this app only)',
          onPressed: widget.engine.unreadSmsCount == 0
              ? null
              : widget.engine.markAllSmsRead,
          icon: const Icon(
            Icons.done_all_rounded,
            size: 19,
            color: Palette.accent,
          ),
        ),
        IconButton(
          tooltip: 'Read inbox',
          onPressed: _loading ? null : _load,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(
                  Icons.refresh_rounded,
                  size: 19,
                  color: Palette.accent,
                ),
        ),
      ],
    ),
    child: _loading && widget.engine.smsMessages == null
        ? const Text('Reading the inbox…')
        : (_error ?? widget.engine.smsError) != null
        ? Text(
            (_error ?? widget.engine.smsError)!,
            style: const TextStyle(color: Palette.warn),
          )
        : widget.engine.smsMessages == null
        ? Text(
            'Checking for new messages automatically. You can also refresh manually. Messages are never marked as read or deleted. SMS only works when you sign in with the modem\'s own user account from the label under the modem, not Admin.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        : widget.engine.smsMessages!.isEmpty
        ? Text(
            'No messages in the inbox.',
            style: Theme.of(context).textTheme.bodyMedium,
          )
        : _scroll(
            Column(
              children: [
                for (final message in widget.engine.smsMessages!)
                  InkWell(
                    onTap: () => _showMessage(message),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 4,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            widget.engine.isSmsRead(message)
                                ? Icons.mark_email_read_outlined
                                : Icons.mark_email_unread_rounded,
                            size: 18,
                            color: widget.engine.isSmsRead(message)
                                ? Palette.muted
                                : Palette.accent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        message.sender.isEmpty
                                            ? 'Unknown sender'
                                            : message.sender,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                    ),
                                    if (message.date.isNotEmpty)
                                      Text(
                                        jalaliDateTime(message.date),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  message.content,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: Palette.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
  );
}

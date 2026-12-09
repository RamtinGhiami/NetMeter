import 'i18n.dart';
import 'package:flutter/material.dart';

import '../core/engine.dart';
import 'sms_compose.dart';
import 'sms_inbox.dart';
import 'theme.dart';
import 'widgets.dart';

/// SMS page: stat tiles that filter the list below, a send form and the scrolling message list.
class SmsPage extends StatefulWidget {
  const SmsPage({super.key, required this.engine});
  final Engine engine;

  @override
  State<SmsPage> createState() => _SmsPageState();
}

class _SmsPageState extends State<SmsPage> {
  String _filter = 'received'; // received | unread | sent

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) => SmoothList(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          Row(children: [
            Expanded(child: Text(tr('SMS'), style: Theme.of(context).textTheme.titleLarge)),
            HintIcon('${tr('New messages appear here automatically.')}\n${tr('Dates are shown in the Persian calendar.')}'),
          ]),
          if (engine.smsMessages != null) ...[
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _stat(context, 'received', tr('Received'), Icons.inbox_rounded, engine.receivedSms.length)),
                const SizedBox(width: 10),
                Expanded(child: _stat(context, 'unread', tr('Unread'), Icons.mark_email_unread_rounded, engine.unreadSmsCount, hot: engine.unreadSmsCount > 0)),
                const SizedBox(width: 10),
                Expanded(child: _stat(context, 'sent', tr('Sent'), Icons.send_rounded, engine.sentSms.length)),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          SmsComposeButton(engine: engine),
          const SizedBox(height: 12),
          SmsInboxCard(
            key: ValueKey(_filter),
            engine: engine,
            maxListHeight: 340,
            sent: _filter == 'sent',
            unreadOnly: _filter == 'unread',
          ),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, String id, String title, IconData icon, int n, {bool hot = false}) {
    final on = _filter == id;
    final text = Theme.of(context).textTheme;
    return Material(
      color: on ? Palette.accent.withValues(alpha: 0.16) : Palette.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => _filter = id),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? Palette.accent : Colors.transparent, width: 1.2),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Row(children: [
              Icon(icon, size: 16, color: on ? Palette.accent : Palette.muted),
              const SizedBox(width: 6),
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 6),
            Text('$n', style: text.titleLarge?.copyWith(color: hot ? Palette.accent : null)),
          ]),
        ),
      ),
    );
  }
}

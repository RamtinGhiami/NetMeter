import 'package:flutter/material.dart';

import '../core/engine.dart';
import 'sms_compose.dart';
import 'sms_inbox.dart';
import 'widgets.dart';

/// All received messages in one scrolling page. Opening a message marks it read in this app only.
class SmsPage extends StatelessWidget {
  const SmsPage({super.key, required this.engine});
  final Engine engine;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: engine,
    builder: (context, _) => SmoothList(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        Text('SMS', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          engine.smsMessages == null
              ? 'New messages appear here automatically.'
              : '${engine.smsMessages!.length} messages, ${engine.unreadSmsCount} unread. Dates are shown in the Persian calendar.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        SmsComposeCard(engine: engine),
        const SizedBox(height: 12),
        SmsInboxCard(engine: engine),
      ],
    ),
  );
}

import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/store.dart';
import 'theme.dart';
import 'i18n.dart';
import 'widgets.dart';

/// Every device the router has shown, with the name and category you gave it.
class DevicesPage extends StatelessWidget {
  const DevicesPage({super.key, required this.engine});
  final Engine engine;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: engine,
        builder: (context, _) {
          final list = engine.store.devices.values.toList()
            ..sort((a, b) {
              if (a.online != b.online) return a.online ? -1 : 1;
              return a.display.toLowerCase().compareTo(b.display.toLowerCase());
            });
          return SmoothList(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              Row(children: [
                Expanded(child: Text(tr('Devices'), style: Theme.of(context).textTheme.titleLarge)),
                HintIcon(tr('Tap a device to name it and pick a category.')),
              ]),
              const SizedBox(height: 8),
              if (list.isEmpty) InfoCard(child: Text(tr('No devices yet. They appear after the first successful connection.'), style: Theme.of(context).textTheme.bodyMedium)),
              for (final d in list) Padding(padding: const EdgeInsets.only(bottom: 10), child: _tile(context, d)),
            ],
          );
        },
      );

  Widget _tile(BuildContext context, Device d) {
    final s = engine.deviceStats(d.mac);
    final usage = (engine.perDeviceUsage || d.isLocal) ? '${engine.estimated && !d.isLocal ? '~' : ''}${formatBytes(s.bytesToday)} today' : 'online ${formatSpan(s.secsToday)} today';
    return InfoCard(
      onTap: () => _edit(context, d),
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: Palette.cardHigh, borderRadius: BorderRadius.circular(12)),
          child: Icon(_icon(d.category, d.conn), size: 22, color: d.online ? Palette.accent : Palette.muted),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.display + (d.isLocal ? tr('  (this PC)') : ''), style: Theme.of(context).textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text([if (d.category.isNotEmpty) tr(d.category), tr(d.conn), d.ip, usage].where((e) => e.isNotEmpty).join(', '), style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        StatusPill(d.online ? tr('Online') : tr('Offline'), color: d.online ? Palette.ok : Palette.muted),
      ]),
    );
  }

  IconData _icon(String cat, String conn) => switch (cat) {
        'Phone' => Icons.smartphone_rounded,
        'Computer' => Icons.computer_rounded,
        'Tablet' => Icons.tablet_rounded,
        'TV' => Icons.tv_rounded,
        'Console' => Icons.sports_esports_rounded,
        'Smart home' => Icons.lightbulb_rounded,
        'Guest' => Icons.person_outline_rounded,
        _ => conn == tr('Ethernet') ? Icons.settings_ethernet_rounded : Icons.wifi_rounded,
      };

  Future<void> _edit(BuildContext context, Device d) async {
    final nameCtl = TextEditingController(text: d.name);
    var cat = d.category;
    final s = engine.deviceStats(d.mac);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: Palette.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(d.display),
          content: SizedBox(
            width: 340,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${d.mac}\n${d.ip}  ${tr(d.conn)}', style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: InfoCard(title: tr('Online time'), icon: Icons.schedule_rounded, background: Palette.cardHigh, child: Text(formatSpan(s.secsPeriod), style: Theme.of(ctx).textTheme.titleLarge))),
                if (engine.perDeviceUsage || d.isLocal) ...[
                  const SizedBox(width: 10),
                  Expanded(child: InfoCard(title: tr('Usage'), icon: Icons.data_usage_rounded, background: Palette.cardHigh, child: Text(formatBytes(s.bytesPeriod), style: Theme.of(ctx).textTheme.titleLarge))),
                ],
              ]),
              const SizedBox(height: 14),
              TextField(controller: nameCtl, maxLength: 40, decoration: InputDecoration(labelText: tr('Name'), hintText: d.hostName)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in categories)
                  ChoiceChip(
                    selected: cat == c,
                    label: Text(tr(c)),
                    showCheckmark: false,
                    selectedColor: Palette.accent,
                    backgroundColor: Palette.cardHigh,
                    side: BorderSide.none,
                    labelStyle: TextStyle(color: cat == c ? Colors.white : Palette.muted, fontWeight: FontWeight.w600),
                    onSelected: (_) => setState(() => cat = cat == c ? '' : c),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
            FilledButton(
              onPressed: () {
                engine.setDeviceMeta(d.mac, name: nameCtl.text, category: cat);
                Navigator.pop(ctx);
              },
              child: Text(tr('Save')),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/jalali.dart';
import '../core/engine_tools.dart';
import '../core/web_server.dart';
import 'theme.dart';
import 'i18n.dart';
import 'usage_explorer.dart';
import 'widgets.dart';
import 'sms_inbox.dart';
import '../core/updater.dart';

/// Overview: connection state, router usage today and this period, this PC, and a 14-day chart.
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.engine,
    required this.web,
    required this.updater,
    required this.installUpdate,
    required this.goTo,
  });
  final Engine engine;
  final WebServer web;
  final AppUpdater updater;
  final Future<void> Function(File installer) installUpdate;
  final ValueChanged<int> goTo;

  Future<void> _promptUpdate(BuildContext context) async {
    final update = updater.available;
    if (update == null || updater.downloading) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${tr('Update to')} ${update.version}?'),
        content: Text(
          tr('CPE5 Meter will download and install the update, then reopen automatically.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Later')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Update now')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final installer = await updater.downloadInstaller();
      await installUpdate(installer);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(updater.error ?? 'Update failed: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: engine,
    builder: (context, _) {
      final today = engine.sumWan(engine.today);
      final period = engine.sumWan(engine.periodStart);
      final pcToday = engine.sumPc(engine.today);
      final pcPeriod = engine.sumPc(engine.periodStart);
      final online = engine.hosts.where((h) => h.active).length;
      final text = Theme.of(context).textTheme;
      return SmoothList(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          Row(
            children: [
              Text('CPE5 Meter', style: text.titleLarge),
              const SizedBox(width: 10),
              Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: _statusPill())),
              IconButton(
                tooltip: tr('Day or night'),
                visualDensity: VisualDensity.compact,
                onPressed: () => animatedThemeChange(() {
                  final m = Palette.light ? 'dark' : 'light';
                  engine.config.themeMode = m;
                  engine.config.save();
                  themeModeNotifier.value = themeModeFrom(m);
                }),
                icon: Icon(Palette.light ? Icons.dark_mode_rounded : Icons.light_mode_rounded, size: 20, color: Palette.muted),
              ),
              IconButton(
                tooltip: tr('Language'),
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  final v = isFa ? 'en' : 'fa';
                  engine.config.language = v;
                  engine.config.save();
                  languageNotifier.value = v;
                },
                icon: Icon(Icons.translate_rounded, size: 20, color: Palette.muted),
              ),
              ListenableBuilder(
                listenable: updater,
                builder: (context, _) {
                  if (updater.available == null) return const SizedBox.shrink();
                  return Tooltip(
                    message: '${tr('Update to')} ${updater.available!.version}',
                    child: TextButton.icon(
                      onPressed: updater.downloading
                          ? null
                          : () => _promptUpdate(context),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: updater.downloading
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                value: updater.progress,
                              ),
                            )
                          : const Icon(
                              Icons.system_update_alt_rounded,
                              size: 16,
                            ),
                      label: Text(
                        updater.downloading && updater.progress != null
                            ? '${(updater.progress! * 100).round()}%'
                            : tr('Update'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: tr('Open the dashboard in your browser'),
                onPressed: web.open,
                icon: Icon(
                  Icons.open_in_browser_rounded,
                  color: Palette.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (engine.status != 'connected' && engine.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InfoCard(
                background: Palette.cardHigh,
                icon: Icons.info_outline_rounded,
                title: engine.status == 'setup' ? tr('Set up') : tr('Not connected'),
                onTap: () => goTo(3),
                child: Text(tr(engine.error!), style: text.bodyMedium),
              ),
            ),
          InfoCard(
            title: tr('Router, today'),
            icon: Icons.router_rounded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatBytes(today.$1 + today.$2),
                  style: text.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '${tr('Down')} ${formatBytes(today.$1)}   ${tr('Up')} ${formatBytes(today.$2)}',
                  style: text.bodySmall,
                ),
                if (engine.wan != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${tr('Now: down')} ${formatRate(engine.wan!.downRate)}, ${tr('up')} ${formatRate(engine.wan!.upRate)}',
                    style: text.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SmsInboxCard(engine: engine, maxListHeight: 230),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InfoCard(
                  title: tr('This period'),
                  icon: Icons.calendar_month_rounded,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatBytes(period.$1 + period.$2),
                        style: text.titleLarge,
                      ),
                      Text(
                        '${tr('since')} ${_date(engine.periodStart)}',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InfoCard(
                  title: tr('This PC'),
                  icon: Icons.laptop_windows_rounded,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        engine.pcSupported
                            ? formatBytes(pcToday.$1 + pcToday.$2)
                            : 'n/a',
                        style: text.titleLarge,
                      ),
                      Text(
                        '${tr('today')}, ${formatBytes(pcPeriod.$1 + pcPeriod.$2)} ${tr('period')}',
                        style: text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (engine.config.quotaGb > 0) ...[
            _quotaCard(context),
            const SizedBox(height: 12),
          ],
          UsageExplorer(engine: engine),
          const SizedBox(height: 12),
          InfoCard(
            title: tr('Router usage by month'),
            icon: Icons.bar_chart_rounded,
            child: Builder(builder: (_) {
              final months = engine.lastMonths(12);
              return HoverBars(
                height: 140,
                count: months.length,
                painter: (g) => _BarsPainter(months, months: true, grow: g),
                tip: (i) => '${_monthTitle(months[i].$1)}: ${formatBytes(months[i].$2)}',
              );
            }),
          ),
          const SizedBox(height: 12),
          _topDevices(context),
          const SizedBox(height: 12),
          InfoCard(
            title: tr('Devices'),
            icon: Icons.devices_other_rounded,
            onTap: () => goTo(2),
            trailing: engine.perDeviceUsage ? null : HintIcon(tr('This router does not report traffic per device, so devices show connection time. This PC shows its own measured traffic.')),
            child: Text(
              '$online ${tr('online of')} ${engine.store.devices.length} ${tr('known')}',
              style: text.bodyMedium,
            ),
          ),
        ],
      );
    },
  );

  Widget _quotaCard(BuildContext context) {
    final q = engine.quota;
    final text = Theme.of(context).textTheme;
    final frac = q.cap == 0 ? 0.0 : (q.used / q.cap).clamp(0.0, 1.0);
    final over = q.projected > q.cap;
    return InfoCard(
      title: tr('Allowance'),
      icon: Icons.data_usage_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${formatBytes(q.used)} of ${formatBytes(q.cap)}',
            style: text.titleLarge,
          ),
          const SizedBox(height: 8),
          MeterBar(
            fraction: frac,
            color: q.used >= q.cap
                ? Palette.danger
                : (over ? Palette.warn : Palette.accent),
          ),
          const SizedBox(height: 8),
          Text(
            '${tr('At this pace:')} ${formatBytes(q.projected)} ${tr('by the end of the period')}${over ? tr(' (over the allowance)') : ''}',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _topDevices(BuildContext context) {
    final top = engine.topDevices(5);
    final text = Theme.of(context).textTheme;
    final maxV = top.isEmpty ? 1 : top.first.$2;
    return InfoCard(
      title: engine.perDeviceUsage
          ? tr('Heaviest devices this period')
          : tr('Most active devices this period'),
      icon: Icons.leaderboard_rounded,
      onTap: () => goTo(2),
      child: top.isEmpty
          ? Text(tr('No data yet.'), style: text.bodyMedium)
          : Column(
              children: [
                for (final t in top)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(
                            t.$1.display,
                            style: text.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(child: MeterBar(fraction: t.$2 / maxV)),
                        SizedBox(
                          width: 64,
                          child: Text(
                            engine.perDeviceUsage
                                ? formatBytes(t.$2)
                                : formatSpan(t.$2),
                            textAlign: TextAlign.end,
                            style: text.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _statusPill() => switch (engine.status) {
    'connected' => StatusPill(tr('Connected'), color: Palette.ok),
    'connecting' => StatusPill(tr('Connecting'), color: Palette.warn),
    'blocked' => StatusPill(tr('Paused'), color: Palette.danger),
    'offline' => StatusPill(tr('Router unreachable'), color: Palette.warn),
    'error' => StatusPill(tr('Error'), color: Palette.danger),
    _ => StatusPill(tr('Set up needed'), color: Palette.warn),
  };
}

const _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _date(DateTime d) => shortDate(d);

String _monthTitle(DateTime d) {
  if (!jalaliOn()) return '${_monthNames[d.month - 1]} ${d.year}';
  final j = jalaliOf(d.add(const Duration(days: 14)));
  return '${jalaliMonthNames[j[1] - 1]} ${j[0]}';
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.data, {this.months = false, this.grow = const []});
  final List<(DateTime, int)> data;
  final bool months;
  final List<double> grow;

  @override
  void paint(Canvas canvas, Size size) {
    final maxV = data.fold<int>(1, (m, e) => e.$2 > m ? e.$2 : m);
    const labelH = 16.0;
    final chartH = size.height - labelH;
    final slot = size.width / data.length;
    final dim = Paint()..color = Palette.cardHigh;
    for (var i = 0; i < data.length; i++) {
      final g = i < grow.length ? grow[i] : 0.0;
      final h = (data[i].$2 == 0
              ? 3.0
              : (data[i].$2 / maxV * (chartH - 14)).clamp(3.0, chartH)) +
          6 * g;
      final bw = slot * 0.64 * (1 + .22 * g);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * slot + (slot - bw) / 2, chartH - h, bw, h),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, data[i].$2 == 0 ? dim : Paint()..color = Palette.accent);
      if (months || i == data.length - 1 || i % 3 == 0) {
        final tp = TextPainter(
          text: TextSpan(
            text: months
                ? (jalaliOn() ? '${jalaliOf(data[i].$1.add(const Duration(days: 14)))[1]}' : _monthNames[data[i].$1.month - 1])
                : '${data[i].$1.day}',
            style: TextStyle(color: Palette.muted, fontSize: 10),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(i * slot + (slot - tp.width) / 2, chartH + 3));
      }
    }
    final top = TextPainter(
      text: TextSpan(
        text: 'max ${formatBytes(maxV)}',
        style: TextStyle(color: Palette.muted, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    top.paint(canvas, Offset.zero);
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => true;
}

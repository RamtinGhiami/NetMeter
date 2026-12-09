import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import 'theme.dart';
import 'i18n.dart';
import '../core/engine.dart';
import '../core/engine_tools.dart';
import '../core/sms_api.dart';
import '../core/web_server.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.engine, required this.web});
  final Engine engine;
  final WebServer web;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final _host = TextEditingController(text: widget.engine.config.host);
  late final _user = TextEditingController(text: widget.engine.config.username);
  late final _pass = TextEditingController(text: widget.engine.config.password);
  late final _quota = TextEditingController(text: widget.engine.config.quotaGb == 0 ? '' : '${widget.engine.config.quotaGb}');
  late int _interval = widget.engine.config.intervalSec;
  late int _resetDay = widget.engine.config.resetDay;
  late bool _autostart = widget.engine.config.autostart;
  late bool _startHidden = widget.engine.config.startHidden;
  late bool _sampling = widget.engine.config.deviceSampling;
  late int _sampleEvery = widget.engine.config.sampleEverySec;
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.engine;
    final text = Theme.of(context).textTheme;
    return SmoothList(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        Text('Settings', style: text.titleLarge),
        const SizedBox(height: 12),
        InfoCard(
          title: tr('Router'),
          icon: Icons.router_rounded,
          trailing: HintIcon(tr('Hint:username')),
          child: Column(children: [
            TextField(controller: _host, decoration: InputDecoration(labelText: tr('Router address'))),
            const SizedBox(height: 10),
            TextField(controller: _user, decoration: InputDecoration(labelText: tr('Username'))),
            const SizedBox(height: 10),
            TextField(
              controller: _pass,
              obscureText: !_show,
              decoration: InputDecoration(
                labelText: tr('Password'),
                suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20), onPressed: () => setState(() => _show = !_show)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        InfoCard(
          title: tr('Recording'),
          icon: Icons.timer_rounded,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('Check the router every'), style: text.bodySmall),
            const SizedBox(height: 6),
            Segmented<int>(
              value: _interval,
              onChanged: (v) => setState(() => _interval = v),
              options: [(10, '10 ${tr('s')}', Icons.bolt_rounded), (20, '20 ${tr('s')}', Icons.timer_rounded), (60, tr('1 min'), Icons.timer_outlined)],
            ),
            const SizedBox(height: 14),
            Text(tr('Billing period starts on day'), style: text.bodySmall),
            Row(children: [
              Expanded(child: Slider(min: 1, max: 28, divisions: 27, value: _resetDay.toDouble(), onChanged: (v) => setState(() => _resetDay = v.round()))),
              SizedBox(width: 28, child: Text('$_resetDay', textAlign: TextAlign.end)),
            ]),
            const SizedBox(height: 4),
            TextField(
              controller: _quota,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: tr('Monthly allowance in GB (optional, for the forecast and alerts)')),
            ),
            SizedBox(height: 10),
            Text(tr('Appearance')),
            SizedBox(height: 8),
            Segmented<String>(
              value: widget.engine.config.themeMode,
              options: [('system', tr('System'), Icons.brightness_auto_rounded), ('light', tr('Day'), Icons.light_mode_rounded), ('dark', tr('Night'), Icons.dark_mode_rounded)],
              onChanged: (v) {
                animatedThemeChange(() {
                  widget.engine.config.themeMode = v;
                  widget.engine.config.save();
                  themeModeNotifier.value = themeModeFrom(v);
                });
                setState(() {});
              },
            ),
            const SizedBox(height: 10),
            Text(tr('Language')),
            const SizedBox(height: 8),
            Segmented<String>(
              value: widget.engine.config.language,
              options: const [('en', 'English', Icons.language_rounded), ('fa', 'فارسی', Icons.translate_rounded)],
              onChanged: (v) {
                widget.engine.config.language = v;
                widget.engine.config.save();
                languageNotifier.value = v;
              },
            ),
            const SizedBox(height: 10),
            ToggleTile(title: tr('Start with Windows'), subtitle: tr('Runs quietly in the tray'), value: _autostart, onChanged: (v) => setState(() => _autostart = v)),
            if (_autostart) ToggleTile(title: tr('Start hidden'), subtitle: tr('Only the tray icon after start-up; the window never pops up'), value: _startHidden, onChanged: (v) => setState(() => _startHidden = v)),
          ]),
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: e,
          builder: (context, _) => Row(children: [
            Expanded(
              child: FilledButton(
                onPressed: () async {
                  await e.applySettings(host: _host.text, username: _user.text, password: _pass.text, intervalSec: _interval, resetDay: _resetDay, autostart: _autostart, startHidden: _startHidden, quotaGb: int.tryParse(_quota.text) ?? 0, deviceSampling: _sampling, sampleEverySec: _sampleEvery);
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Saved'))));
                },
                child: Text(tr('Save and connect')),
              ),
            ),
            if (e.authBlocked) ...[
              const SizedBox(width: 10),
              OutlinedButton(onPressed: e.retryLogin, child: Text(tr('Try again'))),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        InfoCard(
          title: tr('Usage per device (estimate)'),
          icon: Icons.devices_other_rounded,
          trailing: HintIcon(tr('Hint:device')),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ToggleTile(title: tr('Estimate usage per device'), subtitle: tr('Uses short packet captures on the router'), value: _sampling, onChanged: (v) => setState(() => _sampling = v)),
            if (_sampling) ...[
              SizedBox(height: 10),
              Text(tr('Capture every'), style: text.bodySmall),
              SizedBox(height: 6),
              Segmented<int>(
                value: _sampleEvery,
                onChanged: (v) => setState(() => _sampleEvery = v),
                options: [(60, tr('1 min'), Icons.bolt_rounded), (120, tr('2 min'), Icons.timer_rounded), (300, tr('5 min'), Icons.timer_outlined)],
              ),
            ],
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: widget.web.open, icon: const Icon(Icons.open_in_browser_rounded, size: 18), label: FittedBox(child: Text(tr('Open in browser'), maxLines: 1)))),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                final folder = e.exportCsv();
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${tr('CSV files saved to')} $folder')));
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: FittedBox(child: Text(tr('Export CSV'), maxLines: 1)),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        _ApiCard(engine: e),
        const SizedBox(height: 16),
        Text('CPE5 Meter ${e.version}. Data is kept in %APPDATA%\\NetMeter', style: text.bodySmall),
      ],
    );
  }
}


/// Settings for the SMS API: on/off, LAN access, port, key and an example call.
class _ApiCard extends StatefulWidget {
  const _ApiCard({required this.engine});
  final Engine engine;
  @override
  State<_ApiCard> createState() => _ApiCardState();
}

class _ApiCardState extends State<_ApiCard> {
  List<String> _ips = const [];
  late final _port = TextEditingController(text: '${widget.engine.config.apiPort}');
  bool _showKey = false;

  @override
  void initState() {
    super.initState();
    SmsApiServer.lanAddresses().then((v) {
      if (mounted) setState(() => _ips = v);
    });
  }

  @override
  void dispose() {
    _port.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final c = widget.engine.config;
    c.apiPort = (int.tryParse(_port.text) ?? 47870).clamp(1025, 65535);
    c.save();
    await smsApi?.apply();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.engine.config;
    final text = Theme.of(context).textTheme;
    final host = c.apiLan && _ips.isNotEmpty ? _ips.first : '127.0.0.1';
    final base = 'http://$host:${c.apiPort}';
    return InfoCard(
      title: tr('SMS API'),
      icon: Icons.api_rounded,
      trailing: HintIcon(tr('Hint:api')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ToggleTile(
          title: tr('Enable the API'),
          subtitle: tr('Uses the modem user account'),
          value: c.apiEnabled,
          onChanged: (v) async {
            c.apiEnabled = v;
            await _apply();
          },
        ),
        if (c.apiEnabled) ...[
          ToggleTile(
            title: tr('Allow other devices on the network'),
            subtitle: tr('Off: this PC only'),
            value: c.apiLan,
            onChanged: (v) async {
              c.apiLan = v;
              await _apply();
            },
          ),
          const SizedBox(height: 4),
          Row(children: [
            Expanded(child: Text(base, style: text.bodyMedium, overflow: TextOverflow.ellipsis)),
            SizedBox(
              width: 86,
              child: TextField(
                controller: _port,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
                onSubmitted: (_) => _apply(),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(_showKey ? c.apiKey : '${c.apiKey.substring(0, 6)}••••••••••', style: text.bodyMedium, overflow: TextOverflow.ellipsis)),
            IconButton(visualDensity: VisualDensity.compact, tooltip: tr('Show'), onPressed: () => setState(() => _showKey = !_showKey), icon: Icon(_showKey ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 19)),
            IconButton(visualDensity: VisualDensity.compact, tooltip: tr('Copy key'), onPressed: () => Clipboard.setData(ClipboardData(text: c.apiKey)), icon: const Icon(Icons.copy_rounded, size: 19)),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: tr('New key'),
              onPressed: () async {
                c.apiKey = SmsApiServer.newKey();
                await _apply();
              },
              icon: const Icon(Icons.refresh_rounded, size: 19),
            ),
          ]),
          if (smsApi?.error != null) Text(smsApi!.error!, style: TextStyle(color: Palette.warn)),
          if (c.apiLan && _ips.length > 1) Text('${_ips.join(', ')}', style: text.bodySmall),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(
                  text: 'curl -X POST $base/api/sms/send -H "Authorization: Bearer ${c.apiKey}" -H "Content-Type: application/json" -d "{\\"to\\":\\"09123456789\\",\\"text\\":\\"Hello\\"}"')),
              icon: const Icon(Icons.terminal_rounded, size: 18),
              label: Text(tr('Copy curl example')),
            ),
          ),
        ],
      ]),
    );
  }
}

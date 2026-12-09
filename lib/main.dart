import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:flutter/material.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'core/engine.dart';
import 'core/sms_api.dart';
import 'core/platform_utils.dart';
import 'core/web_server.dart';
import 'core/updater.dart';
import 'ui/shell.dart';
import 'ui/i18n.dart';
import 'core/jalali.dart';
import 'ui/theme.dart';

const appVersion = '0.5.7';
const _instancePort = 47853; // single-instance socket (not shared with any other app)

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final demo = args.contains('--demo'); // made-up data, for screenshots
  final page = int.tryParse(args.where((a) => a.startsWith('--page=')).map((a) => a.substring(7)).firstOrNull ?? '') ?? 0;

  // one copy only: a second start asks the first one to show its window
  ServerSocket? lock;
  try {
    lock = await ServerSocket.bind(InternetAddress.loopbackIPv4, demo ? 47890 : _instancePort);
  } on SocketException {
    try {
      final s = await Socket.connect(InternetAddress.loopbackIPv4, _instancePort, timeout: const Duration(seconds: 2));
      s.write('show');
      await s.flush();
      await s.close();
    } catch (_) {}
    exit(0);
  }

  final minimized = args.contains('--minimized');
  await windowManager.ensureInitialized();
  const options = WindowOptions(
    size: Size(460, 690),
    minimumSize: Size(460, 690),
    maximumSize: Size(460, 690),
    center: true,
    title: 'CPE5 Meter',
    titleBarStyle: TitleBarStyle.hidden,
    backgroundColor: const Color(0xFF101113),
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.setPreventClose(true);
    await windowManager.setResizable(false);
    await windowManager.setMaximizable(false);
    if (!minimized) {
      await windowManager.show();
      await windowManager.focus();
    }
  });

  jalaliOn = () => isFa;
  LaunchAtStartup.instance.setup(appName: 'NetMeterApp', appPath: Platform.resolvedExecutable, args: const ['--minimized'], packageName: 'com.netmeter.netmeter');
  final engine = Engine(
    demo: demo,
    version: appVersion,
    onAutostart: (on, hidden) async {
      // the start-up entry carries the flag, so it must be registered again when the choice changes
      LaunchAtStartup.instance.setup(appName: 'NetMeterApp', appPath: Platform.resolvedExecutable, args: hidden ? const ['--minimized'] : const [], packageName: 'com.netmeter.netmeter');
      if (on) {
        await LaunchAtStartup.instance.enable();
      } else {
        await LaunchAtStartup.instance.disable();
      }
    },
  );
  await engine.start();
  themeModeNotifier.value = themeModeFrom(engine.config.themeMode);
  languageNotifier.value = engine.config.language;
  final web = WebServer(engine);
  await web.start();
  smsApi = SmsApiServer(engine);
  await smsApi!.apply();
  final updater = AppUpdater(appVersion);
  if (!demo) updater.start();
  final host = _TrayHost(engine, web, lock!);
  if (!demo) await host.init();
  lock.listen((client) {
    client.listen((_) => host.showWindow());
  });

  FlutterError.onError = (details) => engine.log('ui error: ${details.exceptionAsString()}');
  ui.PlatformDispatcher.instance.onError = (error, stack) {
    engine.log('error: $error');
    return true;
  };

  final shot = args.where((a) => a.startsWith('--screenshot=')).map((a) => a.substring(13)).firstOrNull;
  runApp(RepaintBoundary(key: _shotKey, child: NetMeterApp(engine: engine, web: web, updater: updater, installUpdate: host.installUpdate, page: page)));
  if (shot != null) unawaited(_saveScreenshot(shot));
}

final _shotKey = GlobalKey();

/// For the README: renders the app's own frame to a PNG (no desktop in it) and exits.
Future<void> _saveScreenshot(String path) async {
  await Future<void>.delayed(const Duration(seconds: 3));
  final boundary = _shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
  exit(0);
}

class NetMeterApp extends StatelessWidget {
  const NetMeterApp({super.key, required this.engine, required this.web, required this.updater, required this.installUpdate, this.page = 0});
  final Engine engine;
  final WebServer web;
  final AppUpdater updater;
  final Future<void> Function(File installer) installUpdate;
  final int page;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([themeModeNotifier, themeTick, languageNotifier]),
        builder: (context, _) {
          final mode = themeModeNotifier.value;
          final system = WidgetsBinding.instance.platformDispatcher.platformBrightness;
          final b = mode == ThemeMode.system ? system : (mode == ThemeMode.light ? Brightness.light : Brightness.dark);
          return MaterialApp(
            title: 'CPE5 Meter',
            debugShowCheckedModeBanner: false,
            locale: const Locale('en', 'US'), // numbers and dates stay English whatever the system language is
            theme: buildTheme(b),
            builder: (context, child) => Directionality(
              textDirection: isFa ? TextDirection.rtl : TextDirection.ltr,
              child: _Repaint(brightness: b, language: languageNotifier.value, child: child!),
            ),
            home: Shell(engine: engine, web: web, updater: updater, installUpdate: installUpdate, initialPage: page),
          );
        },
      );
}

/// Palette colours are read directly, so a brightness change must rebuild every widget once.
class _Repaint extends StatefulWidget {
  const _Repaint({required this.brightness, required this.language, required this.child});
  final Brightness brightness;
  final String language;
  final Widget child;
  @override
  State<_Repaint> createState() => _RepaintState();
}

class _RepaintState extends State<_Repaint> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  Brightness? _last;
  String? _lastLang;
  final _boundary = GlobalKey();
  ui.Image? _snap;
  late final _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    themeChangeHook = _animated;
  }

  @override
  void dispose() {
    themeChangeHook = null;
    WidgetsBinding.instance.removeObserver(this);
    _fade.dispose();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    themeTick.value++;
  }

  /// A picture of the old look stays on top while the new look is drawn underneath, then fades away.
  Future<void> _animated(VoidCallback change) async {
    try {
      final ro = _boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (ro != null && ro.debugNeedsPaint != true) {
        final img = await ro.toImage(pixelRatio: MediaQuery.of(context).devicePixelRatio);
        _snap?.dispose();
        setState(() => _snap = img);
        _fade.value = 0;
      }
    } catch (_) {}
    change();
    if (_snap != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _fade.animateTo(1, curve: const Cubic(0.65, 0, 0.35, 1));
        if (mounted) setState(() => _snap = null);
      });
    }
  }

  void _all(Element e) {
    e.markNeedsBuild();
    e.visitChildren(_all);
  }

  @override
  Widget build(BuildContext context) {
    Palette.applyBrightness(widget.brightness);
    if ((_last != null && _last != widget.brightness) || (_lastLang != null && _lastLang != widget.language)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => (context as Element).visitChildren(_all));
    }
    _last = widget.brightness;
    _lastLang = widget.language;
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(key: _boundary, child: widget.child),
      if (_snap != null)
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _fade,
            builder: (context, _) => ClipPath(clipper: _SlashClipper(_fade.value), child: RawImage(image: _snap, fit: BoxFit.fill)),
          ),
        ),
    ]);
  }
}

/// Keeps the part of the old look the slanted "/" edge has not reached yet; the edge travels left to right
/// (same wipe as the Binesh panel: top edge runs 30% of the width ahead of the bottom edge).
class _SlashClipper extends CustomClipper<Path> {
  _SlashClipper(this.t);
  final double t;

  @override
  Path getClip(Size s) {
    final top = 1.3 * t * s.width;
    final bottom = (-0.3 + 1.3 * t) * s.width;
    return Path()
      ..moveTo(top, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height)
      ..lineTo(bottom, s.height)
      ..close();
  }

  @override
  bool shouldReclip(_SlashClipper old) => old.t != t;
}

/// The tray icon and the close button: closing hides the window, the tray menu quits for real.
class _TrayHost with TrayListener, WindowListener {
  _TrayHost(this.engine, this.web, this.instanceLock);
  final Engine engine;
  final WebServer web;
  final ServerSocket instanceLock;

  Future<void> installUpdate(File installer) async {
    await Process.start(installer.path, const ['/SP-', '/SILENT', '/NORESTART', '/CLOSEAPPLICATIONS', '/AUTOLAUNCH'], mode: ProcessStartMode.detached);
    await web.stop();
    await smsApi?.stop();
    await engine.shutdown();
    await trayManager.destroy();
    await instanceLock.close();
    await windowManager.setPreventClose(false);
    exit(0);
  }

  Future<void> init() async {
    windowManager.addListener(this);
    trayManager.addListener(this);
    final icon = trayIconPath();
    if (File(icon).existsSync()) await trayManager.setIcon(icon);
    await trayManager.setToolTip('CPE5 Meter');
    await trayManager.setContextMenu(Menu(items: [
      MenuItem(key: 'open', label: 'Open CPE5 Meter'),
      MenuItem(key: 'browser', label: 'Open dashboard in browser'),
      MenuItem.separator(),
      MenuItem(key: 'quit', label: 'Quit (stops recording)'),
    ]));
  }

  Future<void> showWindow() async {
    await windowManager.show();
    await windowManager.restore();
    await windowManager.focus();
    // a window shown after hours in the tray can come back blank: ask for a frame, then nudge the size
    WidgetsBinding.instance.scheduleForcedFrame();
    final size = await windowManager.getSize();
    await windowManager.setSize(Size(size.width + 1, size.height));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await windowManager.setSize(size);
    WidgetsBinding.instance.scheduleForcedFrame();
  }

  @override
  void onTrayIconMouseDown() => showWindow();

  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem item) async {
    switch (item.key) {
      case 'open':
        await showWindow();
      case 'browser':
        await web.open();
      case 'quit':
        await engine.shutdown();
        await trayManager.destroy();
        exit(0);
    }
  }

  @override
  void onWindowClose() async {
    await windowManager.hide();
  }
}

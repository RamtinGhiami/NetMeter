import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class ReleaseUpdate {
  const ReleaseUpdate({required this.version, required this.downloadUrl});

  final String version;
  final Uri downloadUrl;
}

/// Checks the public GitHub release feed and downloads its Windows installer.
class AppUpdater extends ChangeNotifier {
  AppUpdater(this.currentVersion);

  final String currentVersion;
  ReleaseUpdate? available;
  bool checking = false;
  bool downloading = false;
  int downloadedBytes = 0;
  int totalBytes = 0;
  String? error;
  Timer? _timer;

  double? get progress => totalBytes > 0
      ? (downloadedBytes / totalBytes).clamp(0.0, 1.0).toDouble()
      : null;

  void start() {
    unawaited(check());
    _timer ??= Timer.periodic(const Duration(hours: 6), (_) => check());
  }

  Future<void> check() async {
    if (checking || downloading || !Platform.isWindows) return;
    checking = true;
    error = null;
    notifyListeners();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client
          .getUrl(
            Uri.https(
              'api.github.com',
              '/repos/RamtinGhiami/NetMeter/releases/latest',
            ),
          )
          .timeout(const Duration(seconds: 15));
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'NetMeter/$currentVersion');
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != HttpStatus.ok) {
        available = null;
        return;
      }
      final release = jsonDecode(
        await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 15)),
      ) as Map<String, dynamic>;
      final version = ('${release['tag_name'] ?? ''}').replaceFirst(
        RegExp(r'^v'),
        '',
      );
      Map<String, dynamic>? asset;
      for (final item in release['assets'] as List<dynamic>? ?? const []) {
        if (item is Map<String, dynamic> &&
            item['name'] == 'NetMeter-Setup-$version.exe') {
          asset = item;
          break;
        }
      }
      final url = Uri.tryParse('${asset?['browser_download_url'] ?? ''}');
      if (_compareVersions(version, currentVersion) <= 0 ||
          release['draft'] == true ||
          release['prerelease'] == true ||
          url == null ||
          url.scheme != 'https' ||
          url.host != 'github.com' ||
          !url.path.startsWith('/RamtinGhiami/NetMeter/releases/download/')) {
        available = null;
      } else {
        available = ReleaseUpdate(version: version, downloadUrl: url);
      }
    } catch (e) {
      error = 'Could not check for updates (${e.runtimeType}).';
      available = null;
    } finally {
      checking = false;
      client.close(force: true);
      notifyListeners();
    }
  }

  Future<File> downloadInstaller() async {
    final update = available;
    if (update == null) throw StateError('No update is available.');
    downloading = true;
    downloadedBytes = 0;
    totalBytes = 0;
    error = null;
    notifyListeners();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    Directory? folder;
    File? installer;
    IOSink? sink;
    try {
      final request = await client
          .getUrl(update.downloadUrl)
          .timeout(const Duration(seconds: 30));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'NetMeter/$currentVersion',
      );
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('GitHub returned HTTP ${response.statusCode}.');
      }
      totalBytes = response.contentLength;
      folder = await Directory.systemTemp.createTemp('netmeter-update-');
      installer = File(
        '${folder.path}${Platform.pathSeparator}NetMeter-Setup-${update.version}.exe',
      );
      sink = installer.openWrite();
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        downloadedBytes += chunk.length;
        notifyListeners();
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (await installer.length() < 1024 * 1024) {
        throw const FormatException('The downloaded installer is incomplete.');
      }
      return installer;
    } catch (e) {
      error = 'Could not download the update (${e.runtimeType}).';
      if (sink != null) await sink.close();
      if (installer != null && await installer.exists()) {
        await installer.delete();
      }
      rethrow;
    } finally {
      downloading = false;
      client.close(force: true);
      notifyListeners();
    }
  }

  static int _compareVersions(String left, String right) {
    List<int> parts(String value) => value
        .split('+')
        .first
        .split('.')
        .map((part) => int.tryParse(part) ?? 0)
        .toList();
    final a = parts(left), b = parts(right);
    for (var i = 0; i < 3; i++) {
      final difference = (i < a.length ? a[i] : 0) - (i < b.length ? b[i] : 0);
      if (difference != 0) return difference;
    }
    return 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

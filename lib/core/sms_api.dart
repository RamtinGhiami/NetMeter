import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'engine.dart';
import 'huawei_client.dart';

/// Optional HTTP API so other programs can send SMS through the modem (off by default).
/// POST /api/sms/send {"to": "0912...", "text": "..."} · GET /api/sms/inbox · GET /api/sms/status
/// Every call needs the key: `Authorization: Bearer <key>` or `X-API-Key: <key>`.
SmsApiServer? smsApi;

class SmsApiServer {
  SmsApiServer(this.engine);
  final Engine engine;
  HttpServer? _server;
  bool _sending = false;
  String? error;

  bool get running => _server != null;
  int get port => engine.config.apiPort;

  static String newKey() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  /// The addresses other devices can reach this PC on (give it a fixed address in the router: DHCP reservation).
  static Future<List<String>> lanAddresses() async {
    try {
      final list = await NetworkInterface.list(type: InternetAddressType.IPv4);
      return [for (final i in list) for (final a in i.addresses) if (!a.isLoopback && !a.address.startsWith('169.254.')) a.address];
    } catch (_) {
      return const [];
    }
  }

  Future<void> apply() async {
    await stop();
    final c = engine.config;
    if (!c.apiEnabled) return;
    if (c.apiKey.length < 16) {
      c.apiKey = newKey();
      c.save();
    }
    try {
      _server = await HttpServer.bind(c.apiLan ? InternetAddress.anyIPv4 : InternetAddress.loopbackIPv4, c.apiPort);
      _server!.listen(_handle, onError: (_) {});
      error = null;
    } on SocketException catch (e) {
      error = 'Port ${c.apiPort} is not available (${e.osError?.message ?? e.message}).';
    }
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  bool _authorised(HttpRequest r) {
    final h = r.headers.value('authorization') ?? '';
    final given = h.toLowerCase().startsWith('bearer ') ? h.substring(7).trim() : (r.headers.value('x-api-key') ?? '');
    final key = engine.config.apiKey;
    if (given.length != key.length) return false;
    var diff = 0;
    for (var i = 0; i < key.length; i++) {
      diff |= given.codeUnitAt(i) ^ key.codeUnitAt(i);
    }
    return diff == 0;
  }

  void _json(HttpResponse r, int code, Object body) {
    r.statusCode = code;
    r.headers
      ..set('Content-Type', 'application/json; charset=utf-8')
      ..set('Cache-Control', 'no-store');
    r.write(jsonEncode(body));
    r.close();
  }

  Future<void> _handle(HttpRequest r) async {
    try {
      if (!_authorised(r)) return _json(r.response, 401, {'ok': false, 'error': 'invalid or missing API key'});
      final path = r.uri.path;
      if (r.method == 'GET' && path == '/api/sms/status') {
        return _json(r.response, 200, {'ok': true, 'router': engine.status, 'busy': _sending});
      }
      if (r.method == 'GET' && path == '/api/sms/inbox') {
        final limit = int.tryParse(r.uri.queryParameters['limit'] ?? '') ?? 20;
        final list = (engine.smsMessages ?? const <SmsMessage>[]).take(limit.clamp(1, 100));
        return _json(r.response, 200, {
          'ok': true,
          'messages': [for (final m in list) {'from': m.sender, 'date': m.date, 'text': m.content, 'read': engine.isSmsRead(m)}],
        });
      }
      if (r.method == 'POST' && path == '/api/sms/send') {
        final raw = await utf8.decoder.bind(r).join().timeout(const Duration(seconds: 10));
        if (raw.length > 8192) return _json(r.response, 413, {'ok': false, 'error': 'body too large'});
        final j = jsonDecode(raw);
        if (j is! Map) return _json(r.response, 400, {'ok': false, 'error': 'JSON object expected'});
        final to = j['to'];
        final phones = [
          if (to is String) ...to.split(RegExp(r'[;,\s]+')) else if (to is List) ...to.map((e) => '$e'),
        ].map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        final text = (j['text'] ?? '').toString();
        final phoneOk = RegExp(r'^\+?[0-9]{5,15}$');
        if (phones.isEmpty || phones.length > 20 || phones.any((p) => !phoneOk.hasMatch(p))) {
          return _json(r.response, 400, {'ok': false, 'error': '"to" must hold 1-20 phone numbers (digits, optional +)'});
        }
        if (text.isEmpty || text.length > 1000) return _json(r.response, 400, {'ok': false, 'error': '"text" must be 1-1000 characters'});
        if (_sending) return _json(r.response, 429, {'ok': false, 'error': 'another message is being sent'});
        _sending = true;
        try {
          final res = await engine.sendSms(phones, text);
          return _json(r.response, res.ok ? 200 : 502, {'ok': res.ok, 'sent': res.sent, 'failed': res.failed, if (res.failCode.isNotEmpty) 'code': res.failCode});
        } on RouterError catch (e) {
          return _json(r.response, e.kind == 'busy' ? 503 : 502, {'ok': false, 'error': e.message});
        } finally {
          _sending = false;
        }
      }
      _json(r.response, 404, {'ok': false, 'error': 'not found'});
    } catch (_) {
      try {
        _json(r.response, 400, {'ok': false, 'error': 'bad request'});
      } catch (_) {}
    }
  }
}

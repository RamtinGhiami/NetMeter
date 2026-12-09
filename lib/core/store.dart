// Settings and recorded history, as two small JSON files in %APPDATA%\NetMeter. The router password is kept encrypted with
// Windows DPAPI (for this Windows user only), never as plain text.
import 'dart:convert';
import 'dart:io';

import 'platform_utils.dart';

const categories = ['Phone', 'Computer', 'Tablet', 'TV', 'Console', 'Smart home', 'Guest', 'Other'];

String dayKey(DateTime t) => '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

Directory dataDir() => appDataDir();

/// Which SMS the user has opened in this app. The router's own read flags are never changed.
class SmsReadStore {
  static File get _file => File('${dataDir().path}${Platform.pathSeparator}sms_read.json');

  static Set<String> load() {
    try {
      return (jsonDecode(_file.readAsStringSync()) as List).map((e) => '$e').toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static void save(Set<String> keys) {
    try {
      final list = keys.toList();
      final keep = list.length > 2000 ? list.sublist(list.length - 2000) : list;
      _file.writeAsStringSync(jsonEncode(keep));
    } catch (_) {}
  }
}

class Config {
  Config({this.host = '192.168.70.1', this.username = 'Admin', this.password = '', this.intervalSec = 20, this.resetDay = 1, this.autostart = true, this.quotaGb = 0, this.deviceSampling = false, this.sampleEverySec = 120});
  String host, username, password;
  int intervalSec, resetDay, quotaGb; // quotaGb 0 = no monthly allowance set
  bool autostart;

  /// When started by Windows, stay in the tray and do not open the window.
  bool startHidden = true;

  /// 'system', 'light' or 'dark'.
  String themeMode = 'system';

  /// 'en' or 'fa'.
  String language = 'en';

  /// Optional SMS API for other programs (off by default).
  bool apiEnabled = false, apiLan = false;
  int apiPort = 47870;
  String apiKey = '';

  /// Estimate the usage of each device with short packet captures on the router (off by default).
  bool deviceSampling;
  int sampleEverySec;

  static File get _file => File('${dataDir().path}${Platform.pathSeparator}config.json');

  static Config load() {
    final c = Config();
    try {
      final j = jsonDecode(_file.readAsStringSync()) as Map<String, dynamic>;
      c.host = j['host'] ?? c.host;
      c.username = j['username'] ?? c.username;
      c.intervalSec = (j['intervalSec'] ?? c.intervalSec) as int;
      c.resetDay = (j['resetDay'] ?? c.resetDay) as int;
      c.autostart = j['autostart'] ?? c.autostart;
      c.startHidden = j['startHidden'] ?? true;
      c.themeMode = j['themeMode'] ?? 'system';
      c.language = j['language'] ?? 'en';
      c.apiEnabled = j['apiEnabled'] ?? false;
      c.apiLan = j['apiLan'] ?? false;
      c.apiPort = (j['apiPort'] ?? 47870) as int;
      final k = j['apiKey'] as String?;
      if (k != null && k.isNotEmpty) c.apiKey = unprotectSecret(k) ?? '';
      c.quotaGb = (j['quotaGb'] ?? 0) as int;
      c.deviceSampling = j['deviceSampling'] ?? false;
      c.sampleEverySec = (j['sampleEverySec'] ?? 120) as int;
      final enc = j['password'] as String?;
      if (enc != null && enc.isNotEmpty) c.password = unprotectSecret(enc) ?? '';
    } catch (_) {}
    return c;
  }

  void save() {
    final enc = password.isEmpty ? '' : (protectSecret(password) ?? '');
    _file.writeAsStringSync(jsonEncode({
      'host': host,
      'username': username,
      'password': enc,
      'intervalSec': intervalSec,
      'resetDay': resetDay,
      'autostart': autostart,
      'startHidden': startHidden,
      'themeMode': themeMode,
      'language': language,
      'apiEnabled': apiEnabled,
      'apiLan': apiLan,
      'apiPort': apiPort,
      'apiKey': apiKey.isEmpty ? '' : (protectSecret(apiKey) ?? ''),
      'quotaGb': quotaGb,
      'deviceSampling': deviceSampling,
      'sampleEverySec': sampleEverySec,
    }));
    restrictToOwner(_file); // Linux/macOS: the file holds the password, keep it private
  }
}

class Device {
  Device(this.mac)
      : ip = '',
        hostName = '',
        name = '',
        category = '',
        conn = '',
        firstSeen = 0,
        lastSeen = 0,
        online = false,
        isLocal = false;
  final String mac;
  String ip, hostName, name, category, conn;
  int firstSeen, lastSeen; // unix seconds
  bool online, isLocal;

  String get display => name.isNotEmpty ? name : (hostName.isNotEmpty ? hostName : mac);

  Map<String, dynamic> toJson() => {'ip': ip, 'host': hostName, 'name': name, 'cat': category, 'conn': conn, 'first': firstSeen, 'last': lastSeen, 'local': isLocal};

  static Device fromJson(String mac, Map<String, dynamic> j) => Device(mac)
    ..ip = j['ip'] ?? ''
    ..hostName = j['host'] ?? ''
    ..name = j['name'] ?? ''
    ..category = j['cat'] ?? ''
    ..conn = j['conn'] ?? ''
    ..firstSeen = j['first'] ?? 0
    ..lastSeen = j['last'] ?? 0
    ..isLocal = j['local'] ?? false;
}

class DevDay {
  int rx = 0, tx = 0, secs = 0;
  Map<String, dynamic> toJson() => {'rx': rx, 'tx': tx, 's': secs};
  static DevDay fromJson(Map<String, dynamic> j) => DevDay()
    ..rx = j['rx'] ?? 0
    ..tx = j['tx'] ?? 0
    ..secs = j['s'] ?? 0;
}

class DayStat {
  int wanRx = 0, wanTx = 0, pcRx = 0, pcTx = 0;
  /// Router bytes (down + up) per hour of the day, local time.
  List<int> hourly = List.filled(24, 0);
  final Map<String, DevDay> dev = {};
  DevDay devDay(String mac) => dev.putIfAbsent(mac, DevDay.new);
  Map<String, dynamic> toJson() => {'wr': wanRx, 'wt': wanTx, 'pr': pcRx, 'pt': pcTx, 'h': hourly, 'dev': dev.map((k, v) => MapEntry(k, v.toJson()))};
  static DayStat fromJson(Map<String, dynamic> j) {
    final d = DayStat()
      ..wanRx = j['wr'] ?? 0
      ..wanTx = j['wt'] ?? 0
      ..pcRx = j['pr'] ?? 0
      ..pcTx = j['pt'] ?? 0;
    final h = j['h'];
    if (h is List && h.length == 24) d.hourly = h.map((e) => (e as num).toInt()).toList();
    (j['dev'] as Map<String, dynamic>? ?? {}).forEach((k, v) => d.dev[k] = DevDay.fromJson(v as Map<String, dynamic>));
    return d;
  }
}

class Store {
  final Map<String, Device> devices = {};

  /// Phones with a private (random) Wi-Fi address show up under a new MAC while keeping the same name.
  /// Devices with the same name are treated as one: [alias] maps a MAC to the MAC it was merged into.
  Map<String, dynamic> get aliases => (state['alias'] ??= <String, dynamic>{}) as Map<String, dynamic>;

  static const _generic = {'android', 'iphone', 'ipad', 'localhost', 'unknown', '*', 'galaxy'};

  static String _key(Device d) => (d.name.isNotEmpty ? d.name : d.hostName).trim().toLowerCase();

  String canon(String mac) {
    var m = mac;
    for (var i = 0; i < 4 && aliases[m] != null; i++) {
      m = aliases[m] as String;
    }
    return m;
  }

  /// Same-named device already known under another MAC, or null. Generic names are never merged.
  String? sameNamed(String mac, String hostName) {
    final k = hostName.trim().toLowerCase();
    if (k.isEmpty || _generic.contains(k)) return null;
    Device? best;
    for (final d in devices.values) {
      if (d.mac == mac || d.isLocal || _key(d) != k) continue;
      if (best == null || d.lastSeen > best.lastSeen) best = d;
    }
    return best?.mac;
  }

  /// Merges [from] into [into]: history, names and first/last seen. Returns true when something changed.
  void mergeInto(String from, String into) {
    if (from == into) return;
    aliases[from] = into;
    final a = devices.remove(from), b = devices[into];
    if (a != null && b != null) {
      if (a.firstSeen != 0 && (b.firstSeen == 0 || a.firstSeen < b.firstSeen)) b.firstSeen = a.firstSeen;
      if (a.lastSeen > b.lastSeen) {
        b.lastSeen = a.lastSeen;
        if (a.ip.isNotEmpty) b.ip = a.ip;
      }
      if (b.name.isEmpty) b.name = a.name;
      if (b.category.isEmpty) b.category = a.category;
    }
    for (final d in days.values) {
      final x = d.dev.remove(from);
      if (x == null) continue;
      final y = d.devDay(into);
      y.rx += x.rx;
      y.tx += x.tx;
      y.secs += x.secs;
    }
  }

  /// One pass over the known devices: merge those that share a name. Returns how many were merged.
  int mergeSameNamed() {
    var n = 0;
    final byName = <String, List<Device>>{};
    for (final d in devices.values) {
      final k = _key(d);
      if (k.isEmpty || _generic.contains(k) || d.isLocal) continue;
      byName.putIfAbsent(k, () => []).add(d);
    }
    for (final g in byName.values) {
      if (g.length < 2) continue;
      g.sort((x, y) => y.lastSeen.compareTo(x.lastSeen));
      for (final d in g.skip(1)) {
        mergeInto(d.mac, g.first.mac);
        n++;
      }
    }
    return n;
  }
  final Map<String, DayStat> days = {};
  /// Last counter values (router totals, this PC, per device), so a restart does not lose or double count anything.
  Map<String, dynamic> state = {};

  static File get _file => File('${dataDir().path}${Platform.pathSeparator}history.json');

  static Store load() {
    final s = Store();
    try {
      final j = jsonDecode(_file.readAsStringSync()) as Map<String, dynamic>;
      (j['devices'] as Map<String, dynamic>? ?? {}).forEach((k, v) => s.devices[k] = Device.fromJson(k, v as Map<String, dynamic>));
      (j['days'] as Map<String, dynamic>? ?? {}).forEach((k, v) => s.days[k] = DayStat.fromJson(v as Map<String, dynamic>));
      s.state = (j['state'] as Map<String, dynamic>?) ?? {};
    } catch (_) {}
    return s;
  }

  void save() {
    final keep = days.keys.toList()..sort();
    while (keep.length > 400) {
      days.remove(keep.removeAt(0));
    }
    final tmp = File('${_file.path}.tmp');
    tmp.writeAsStringSync(jsonEncode({
      'devices': devices.map((k, v) => MapEntry(k, v.toJson())),
      'days': days.map((k, v) => MapEntry(k, v.toJson())),
      'state': state,
    }));
    tmp.renameSync(_file.path);
  }

  DayStat day(DateTime t) => days.putIfAbsent(dayKey(t), DayStat.new);

  /// First day of the current billing period: [resetDay] of this month, or of last month when it has not come yet.
  static DateTime periodStart(DateTime now, int resetDay) {
    DateTime clamp(int y, int m) {
      final last = DateTime(y, m + 1, 0).day;
      return DateTime(y, m, resetDay > last ? last : resetDay);
    }

    final thisMonth = clamp(now.year, now.month);
    if (!now.isBefore(thisMonth)) return thisMonth;
    return now.month == 1 ? clamp(now.year - 1, 12) : clamp(now.year, now.month - 1);
  }
}

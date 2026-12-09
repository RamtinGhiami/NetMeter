/// Gregorian to Persian (Jalali) calendar, for showing SMS dates the way the user reads them.
List<int> gregorianToJalali(int gy, int gm, int gd) {
  const gDm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  final gy2 = gm > 2 ? gy + 1 : gy;
  var days = 355666 +
      (365 * gy) +
      ((gy2 + 3) ~/ 4) -
      ((gy2 + 99) ~/ 100) +
      ((gy2 + 399) ~/ 400) +
      gd +
      gDm[gm - 1];
  var jy = -1595 + (33 * (days ~/ 12053));
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  final jm = days < 186 ? 1 + (days ~/ 31) : 7 + ((days - 186) ~/ 30);
  final jd = 1 + (days < 186 ? days % 31 : (days - 186) % 30);
  return [jy, jm, jd];
}

/// "2026-12-09 19:13:56" -> "1405/09/18  19:13". Anything unexpected is returned unchanged.
String jalaliDateTime(String value) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}):(\d{2}))?').firstMatch(value.trim());
  if (m == null) return value;
  final j = gregorianToJalali(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  String two(int n) => n.toString().padLeft(2, '0');
  final date = '${j[0]}/${two(j[1])}/${two(j[2])}';
  return m[4] == null ? date : '$date  ${m[4]}:${m[5]}';
}

/// Set by the app: true while the interface language is Persian, so dates are shown as Jalali instead of Gregorian.
bool Function() jalaliOn = () => false;

const jalaliMonthNames = ['فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور', 'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند'];
const jalaliWeekdays = ['دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنجشنبه', 'جمعه', 'شنبه', 'یکشنبه']; // DateTime.weekday 1 = Monday

List<int> jalaliOf(DateTime t) => gregorianToJalali(t.year, t.month, t.day);

/// A short date in the current language: 1405/09/18 in Persian, 2026-12-09 otherwise.
String shortDate(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  if (jalaliOn()) {
    final j = jalaliOf(t);
    return '${j[0]}/${two(j[1])}/${two(j[2])}';
  }
  return '${t.year}-${two(t.month)}-${two(t.day)}';
}

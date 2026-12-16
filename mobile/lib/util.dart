import 'dart:math';

/// Whole number from a JSON value (amounts are stored as integers, but be lenient).
int amt(dynamic v) {
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v.trim()) ?? 0;
  return 0;
}

/// A JSON list of objects, as a live view (writes go to the original list).
List<Map<String, dynamic>> objs(dynamic v) {
  if (v is! List) return <Map<String, dynamic>>[];
  return v.whereType<Map<String, dynamic>>().toList();
}

/// The list stored under [key] in [m], created if missing, so it can be appended to.
List<dynamic> listOf(Map<String, dynamic> m, String key) {
  final v = m[key];
  if (v is List) return v;
  final l = <dynamic>[];
  m[key] = l;
  return l;
}

final _rnd = Random.secure();
const _chars = 'abcdefghijklmnopqrstuvwxyz0123456789';

/// Same shape of id the web app makes (8 base-36 characters).
String uid() => List.generate(8, (_) => _chars[_rnd.nextInt(_chars.length)]).join();

/// Lakh grouping, like the web app: 1,18,300 and −12,135.
String bd(num n) {
  final r = n.round();
  var s = r.abs().toString();
  if (s.length > 3) {
    final last = s.substring(s.length - 3);
    var head = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (head.length > 2) {
      parts.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    if (head.isNotEmpty) parts.insert(0, head);
    s = '${parts.join(',')},$last';
  }
  return (r < 0 ? '−' : '') + s;
}

String signed(num n) => (n > 0 ? '+' : '') + bd(n);

String _two(int n) => n.toString().padLeft(2, '0');

String dayOf(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
String today() => dayOf(DateTime.now());
String ymNow() => today().substring(0, 7);

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

String monthLabel(String ym) {
  final p = ym.split('-');
  if (p.length != 2) return ym;
  final m = int.tryParse(p[1]) ?? 1;
  return '${_months[(m - 1).clamp(0, 11)]} ${p[0]}';
}

String monthShort(String ym) => monthLabel(ym).split(' ').first;

/// '2026-12-16' -> '16 Dec 2026'
String fmtDay(String d) {
  final p = d.split('-');
  if (p.length != 3) return d;
  final m = int.tryParse(p[1]) ?? 1;
  return '${int.tryParse(p[2]) ?? p[2]} ${_months[(m - 1).clamp(0, 11)].substring(0, 3)} ${p[0]}';
}

bool okDay(dynamic d) => d is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d);

/// Move a 'YYYY-MM' month by [by] months.
String shiftMonth(String ym, int by) {
  final p = ym.split('-');
  final d = DateTime(int.parse(p[0]), int.parse(p[1]) + by, 1);
  return '${d.year}-${_two(d.month)}';
}

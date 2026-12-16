import 'util.dart';

/// Budget maths, kept the same as the web app (public/index.html):
/// - "got back" income rows (back = loan id) are lent money paid back: not income, but money in hand
/// - a ticked expense costs its amount, or more if more was logged or allocated
/// - money lent from this month's income lowers Money left until it comes back

List<Map<String, dynamic>> incomeOf(Map<String, dynamic> m) => objs(m['income']);
List<Map<String, dynamic>> expensesOf(Map<String, dynamic> m) => objs(m['expenses']);
List<Map<String, dynamic>> subsOf(Map<String, dynamic> x) => objs(x['sub']);
List<Map<String, dynamic>> catsOf(Map<String, dynamic> m) => objs(m['cats']);

bool isBack(Map<String, dynamic> x) => x['back'] != null && x['back'] != '';
int logged(Map<String, dynamic> x) => subsOf(x).fold(0, (a, s) => a + amt(s['a']));

/// money allocated from income rows to any of [ids] (an expense or its entries)
int allocTo(Map<String, dynamic> m, Set<String> ids) {
  var t = 0;
  for (final x in incomeOf(m)) {
    for (final s in subsOf(x)) {
      if (ids.contains(s['e'])) t += amt(s['a']);
    }
  }
  return t;
}

int costOf(Map<String, dynamic> m, Map<String, dynamic> e) {
  final lg = logged(e);
  final a = amt(e['amt']);
  if (e['paid'] == true) {
    return [a, lg, allocTo(m, {e['id'] as String? ?? ''})].reduce((p, q) => p > q ? p : q);
  }
  return a > lg ? a : lg;
}

/// how much of an expense isn't covered by income allocations yet
int unfunded(Map<String, dynamic> m, Map<String, dynamic> e) {
  final ids = <String>{e['id'] as String? ?? '', ...subsOf(e).map((s) => s['id'] as String? ?? '')};
  return amt(e['amt']) - allocTo(m, ids);
}

/// what is still free on an income row to pay expenses from
int room(Map<String, dynamic> x) {
  final r = amt(x['amt']) - logged(x);
  return r > 0 ? r : 0;
}

class Totals {
  final int inc, back, exp, spent, left, got;
  Totals(this.inc, this.back, this.exp, this.spent, this.left, this.got);
  int get bal => inc + back - spent - left;
}

Totals totals(Map<String, dynamic> m) {
  var inc = 0, back = 0, got = 0, exp = 0, spent = 0, left = 0;
  for (final x in incomeOf(m)) {
    final a = amt(x['amt']);
    if (isBack(x)) {
      back += a;
    } else {
      inc += a;
      if (x['got'] == true) got += a;
    }
  }
  for (final e in expensesOf(m)) {
    final a = amt(e['amt']);
    exp += a;
    final lg = logged(e);
    if (e['paid'] == true) {
      spent += costOf(m, e);
    } else {
      spent += lg;
      left += a - lg > 0 ? a - lg : 0;
    }
  }
  return Totals(inc, back, exp, spent, left, got);
}

class CatSum {
  final String name;
  final int color;
  final List<Map<String, dynamic>> items;
  final int plan, real;
  CatSum(this.name, this.color, this.items, this.plan, this.real);
  int get over => real > plan ? real - plan : 0;
}

int parseColor(dynamic c) {
  if (c is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c)) {
    return 0xFF000000 | int.parse(c.substring(1), radix: 16);
  }
  return 0xFF94A3B8;
}

/// expenses grouped by category, in the category order (unknown categories last)
List<CatSum> categories(Map<String, dynamic> m) {
  final names = <String>[...catsOf(m).map((c) => '${c['name']}')];
  for (final e in expensesOf(m)) {
    final c = '${e['cat']}';
    if (!names.contains(c)) names.add(c);
  }
  final out = <CatSum>[];
  for (final n in names) {
    final items = expensesOf(m).where((e) => '${e['cat']}' == n).toList();
    if (items.isEmpty) continue;
    final cat = catsOf(m).where((c) => '${c['name']}' == n);
    out.add(CatSum(
      n,
      parseColor(cat.isEmpty ? null : cat.first['color']),
      items,
      items.fold(0, (a, e) => a + amt(e['amt'])),
      items.fold(0, (a, e) => a + costOf(m, e)),
    ));
  }
  return out;
}

// ---------- loans ----------

List<Map<String, dynamic>> loansOf(List<dynamic> loans, String dir) =>
    objs(loans).where((l) => l['dir'] == dir).toList();

int paidOf(Map<String, dynamic> l) => objs(l['pays']).fold(0, (a, p) => a + amt(p['a']));
int leftOf(Map<String, dynamic> l) => amt(l['amt']) - paidOf(l);

int paidIn(Map<String, dynamic> l, String ym) =>
    objs(l['pays']).where((p) => '${p['date']}'.startsWith(ym)).fold(0, (a, p) => a + amt(p['a']));

/// money lent from [ym]'s income that hasn't come back yet
int lentOut(List<dynamic> loans, String ym) =>
    loansOf(loans, 'lent').where((l) => l['from'] == ym).fold(0, (a, l) => a + (leftOf(l) > 0 ? leftOf(l) : 0));

/// still owed on loans not lent from [ym]'s income (they come back as "got back" money)
int owedBack(List<dynamic> loans, String ym) {
  if (ym.compareTo(ymNow()) < 0) return 0;
  return loansOf(loans, 'lent')
      .where((l) => l['from'] != ym && '${l['date']}'.length >= 7 && '${l['date']}'.substring(0, 7).compareTo(ym) <= 0)
      .fold(0, (a, l) => a + (leftOf(l) > 0 ? leftOf(l) : 0));
}

/// Start a month from the one before it, like the web app does.
Map<String, dynamic> newMonthFrom(Map<String, dynamic>? src) {
  if (src == null) {
    return <String, dynamic>{
      'cats': <dynamic>[
        <String, dynamic>{'name': 'Wife', 'color': '#db2777'},
        <String, dynamic>{'name': 'Mine', 'color': '#2563eb'},
        <String, dynamic>{'name': 'Basha', 'color': '#d97706'},
        <String, dynamic>{'name': 'Business', 'color': '#059669'},
      ],
      'income': <dynamic>[],
      'expenses': <dynamic>[],
    };
  }
  return <String, dynamic>{
    'cats': catsOf(src).map((c) => <String, dynamic>{'name': c['name'], 'color': c['color']}).toList(),
    'income': incomeOf(src)
        .where((x) => x['loan'] == null && !isBack(x))
        .map((x) => <String, dynamic>{'id': uid(), 'name': x['name'], 'amt': amt(x['amt']), 'got': false, 'sub': <dynamic>[]})
        .toList(),
    'expenses': expensesOf(src)
        .map((e) => <String, dynamic>{
              'id': uid(),
              'name': e['name'],
              'cat': e['cat'],
              'amt': amt(e['amt']),
              'paid': false,
              'track': e['track'] == true,
              'sub': <dynamic>[],
              if (e['loan'] != null) 'loan': e['loan'],
            })
        .toList(),
  };
}

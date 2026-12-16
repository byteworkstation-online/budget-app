import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'calc.dart';
import 'util.dart';

/// Holds the data from the server and makes every change the way the web app does.
/// Each change re-reads the server first and is applied to that fresh copy, so an
/// edit made on the website meanwhile isn't overwritten. Fields this app doesn't
/// know are kept as they are.
class Store extends ChangeNotifier {
  final Api api = Api();
  Map<String, Map<String, dynamic>> months = {};
  List<dynamic> loans = [];
  String cur = ymNow();
  bool loading = true;
  bool busy = false;
  String? error;
  String _sig = '';
  Timer? _timer;

  Map<String, dynamic>? get month => months[cur];

  void start() {
    refresh();
    _timer ??= Timer.periodic(const Duration(seconds: 8), (_) {
      if (!busy) refresh(quiet: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> refresh({bool quiet = false}) async {
    try {
      await _pull();
      error = null;
    } catch (e) {
      if (!quiet || months.isEmpty) error = 'Couldn’t reach the server. $e';
    }
    loading = false;
    notifyListeners();
  }

  Future<bool> _pull() async {
    final m = await api.getMonths();
    final l = await api.getLoans();
    final sig = jsonEncode([m, l]);
    final changed = sig != _sig;
    _sig = sig;
    months = m;
    loans = l;
    return changed;
  }

  void setMonth(String ym) {
    cur = ym;
    notifyListeners();
  }

  /// Run [fn] on fresh data and save what it changed. [fn] may change the month
  /// (returns true to save it) and the loans list (set [loansChanged]).
  Future<bool> _edit(bool Function(Map<String, dynamic>? m, List<dynamic> loans, void Function() loansChanged) fn) async {
    if (busy) return false;
    busy = true;
    notifyListeners();
    try {
      await _pull();
      var lc = false;
      final m = months[cur];
      final saveMonth = fn(m, loans, () => lc = true);
      if (lc) await api.putLoans(loans);
      if (saveMonth && months[cur] != null) await api.putMonth(cur, months[cur]!);
      _sig = '';
      error = null;
      return true;
    } catch (e) {
      error = '$e';
      return false;
    } finally {
      busy = false;
      notifyListeners();
      unawaited(refresh(quiet: true));
    }
  }

  Map<String, dynamic>? _find(List<Map<String, dynamic>> l, String id) {
    for (final x in l) {
      if (x['id'] == id) return x;
    }
    return null;
  }

  // ---------- months ----------

  Future<bool> startMonth() => _edit((m, _, __) {
        if (m != null) return false;
        final prev = months.keys.where((k) => k.compareTo(cur) < 0).toList()..sort();
        months[cur] = newMonthFrom(prev.isEmpty ? null : months[prev.last]);
        return true;
      });

  // ---------- income ----------

  Future<bool> addIncome(String name, int a, bool got) => _edit((m, _, __) {
        if (m == null) return false;
        listOf(m, 'income').add(<String, dynamic>{'id': uid(), 'name': name, 'amt': a, 'got': got, 'sub': <dynamic>[]});
        return true;
      });

  Future<bool> setGot(String id, bool on) => _edit((m, _, __) {
        final x = m == null ? null : _find(incomeOf(m), id);
        if (x == null || isBack(x)) return false;
        x['got'] = on;
        return true;
      });

  Future<bool> editIncome(String id, String name, int a) => _edit((m, _, __) {
        final x = m == null ? null : _find(incomeOf(m), id);
        if (x == null || isBack(x)) return false;
        x['name'] = name;
        x['amt'] = a;
        return true;
      });

  Future<bool> deleteIncome(String id) => _edit((m, _, __) {
        if (m == null) return false;
        listOf(m, 'income').removeWhere((x) => x is Map && x['id'] == id && !isBack(x as Map<String, dynamic>));
        return true;
      });

  // ---------- expenses ----------

  Future<bool> addExpense(String name, int a, String cat, bool paid) => _edit((m, _, __) {
        if (m == null) return false;
        if (!catsOf(m).any((c) => c['name'] == cat)) {
          listOf(m, 'cats').add(<String, dynamic>{'name': cat, 'color': '#94a3b8'});
        }
        listOf(m, 'expenses').add(<String, dynamic>{
          'id': uid(),
          'name': name,
          'cat': cat,
          'amt': a,
          'paid': paid,
          'track': RegExp(r'hath? khoroc', caseSensitive: false).hasMatch(name),
          'sub': <dynamic>[],
          if (paid) 'pay': <String, dynamic>{'date': today(), 'note': '', 'files': <dynamic>[]},
        });
        return true;
      });

  Future<bool> editExpense(String id, String name, int a, String cat) => _edit((m, _, __) {
        final e = m == null ? null : _find(expensesOf(m), id);
        if (e == null) return false;
        e['name'] = name;
        e['amt'] = a;
        e['cat'] = cat;
        return true;
      });

  Future<bool> deleteExpense(String id) => _edit((m, _, __) {
        if (m == null) return false;
        final e = _find(expensesOf(m), id);
        if (e == null) return false;
        if (e['loan'] != null) {
          final skip = listOf(m, 'skipLoans');
          if (!skip.contains(e['loan'])) skip.add(e['loan']);
        }
        listOf(m, 'expenses').removeWhere((x) => x is Map && x['id'] == id);
        return true;
      });

  /// Tick or untick an expense. Ticking can take money from an income row ([fromIncome], [a]).
  /// A row linked to a borrowed loan records (or removes) this month's repayment there.
  Future<bool> setPaid(String id, bool on, {String? fromIncome, int a = 0}) => _edit((m, loans, loansChanged) {
        final e = m == null ? null : _find(expensesOf(m), id);
        if (m == null || e == null) return false;
        if (on) {
          if (fromIncome != null && a > 0) {
            final x = _find(incomeOf(m), fromIncome);
            if (x != null) {
              listOf(x, 'sub').add(<String, dynamic>{'id': uid(), 'n': e['name'], 'a': a, 'd': true, 'e': id});
            }
          }
          e['paid'] = true;
          e['pay'] ??= <String, dynamic>{'date': today(), 'note': '', 'files': <dynamic>[]};
        } else {
          e['paid'] = false;
        }
        final loanId = e['loan'];
        if (loanId != null) {
          final l = _find(loansOf(loans, 'owe'), '$loanId');
          if (l != null) {
            if (on) {
              final need = amt(e['amt']) - paidIn(l, cur);
              if (need > 0) {
                listOf(l, 'pays').add(<String, dynamic>{
                  'id': uid(),
                  'a': need,
                  'date': cur == ymNow() ? today() : '$cur-01',
                  'note': '${e['name']}',
                });
                loansChanged();
              }
            } else {
              listOf(l, 'pays').removeWhere((p) => p is Map && '${p['date']}'.startsWith(cur));
              loansChanged();
            }
          }
        }
        return true;
      });

  /// Log a spend under an expense (ticked, dated today unless [date] is given).
  Future<bool> addEntry(String expId, String name, int a, {String? date}) => _edit((m, _, __) {
        final e = m == null ? null : _find(expensesOf(m), expId);
        if (e == null) return false;
        listOf(e, 'sub').add(<String, dynamic>{
          'id': uid(),
          'n': name,
          'a': a,
          'd': true,
          'pay': <String, dynamic>{'date': date ?? today(), 'note': '', 'files': <dynamic>[]},
        });
        return true;
      });

  Future<bool> deleteEntry(String parentId, String subId) => _edit((m, _, __) {
        if (m == null) return false;
        final p = _find(expensesOf(m), parentId) ?? _find(incomeOf(m), parentId);
        if (p == null) return false;
        listOf(p, 'sub').removeWhere((s) => s is Map && s['id'] == subId);
        return true;
      });

  // ---------- loans ----------

  /// [dir] 'lent' or 'owe'. For lent money, [fromThisMonth] marks it as lent from this month's income.
  Future<bool> addLoan(String dir, String person, int a, {bool fromThisMonth = false, String note = ''}) =>
      _edit((m, loans, loansChanged) {
        loans.add(<String, dynamic>{
          'id': uid(),
          'dir': dir,
          'person': person,
          'amt': a,
          'date': today(),
          'note': note,
          if (dir == 'lent') 'from': fromThisMonth ? cur : 'other',
          'pays': <dynamic>[],
        });
        loansChanged();
        return false;
      });

  Future<bool> addLoanPay(String loanId, int a, String date, {String note = ''}) => _edit((m, loans, loansChanged) {
        final l = _find(objs(loans), loanId);
        if (l == null) return false;
        listOf(l, 'pays').add(<String, dynamic>{'id': uid(), 'a': a, 'date': date, 'note': note});
        loansChanged();
        return false;
      });

  Future<bool> deleteLoanPay(String loanId, String payId) => _edit((m, loans, loansChanged) {
        final l = _find(objs(loans), loanId);
        if (l == null) return false;
        listOf(l, 'pays').removeWhere((p) => p is Map && p['id'] == payId);
        loansChanged();
        return false;
      });

  Future<bool> setLentFrom(String loanId, String from) => _edit((m, loans, loansChanged) {
        final l = _find(objs(loans), loanId);
        if (l == null) return false;
        l['from'] = from;
        loansChanged();
        return false;
      });
}

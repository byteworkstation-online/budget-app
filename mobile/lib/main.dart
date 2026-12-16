import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'add_sheet.dart';
import 'calc.dart';
import 'expenses.dart';
import 'income.dart';
import 'loans.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: C.bg,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.nav,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(BudgetApp(store: Store()..start()));
}

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);
  static Store of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  static Store read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

class BudgetApp extends StatelessWidget {
  final Store store;
  const BudgetApp({super.key, required this.store});
  @override
  Widget build(BuildContext context) => StoreScope(
        store: store,
        child: MaterialApp(
          title: 'Budget',
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          home: const Shell(),
        ),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int tab = 0;
  String? _shownError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) StoreScope.read(context).refresh(quiet: true);
  }

  void go(int t) => setState(() => tab = t);

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    if (s.error != null && s.error != _shownError && s.months.isNotEmpty) {
      _shownError = s.error;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.error!), backgroundColor: C.redBg));
      });
    }
    if (s.error == null) _shownError = null;
    Widget body;
    if (s.loading) {
      body = const Center(child: CircularProgressIndicator(color: C.green));
    } else if (s.months.isEmpty && s.error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(s.error!, textAlign: TextAlign.center, style: muteS),
            const SizedBox(height: 16),
            PrimaryButton('Try again', () => s.refresh()),
          ]),
        ),
      );
    } else {
      body = IndexedStack(index: tab, children: [
        HomeScreen(onTab: go),
        const IncomeScreen(),
        const ExpensesScreen(),
        const LoansScreen(),
      ]);
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          if (s.busy) const LinearProgressIndicator(minHeight: 2, color: C.green, backgroundColor: Colors.transparent),
          Expanded(child: body),
        ]),
      ),
      bottomNavigationBar: _Nav(tab: tab, onTab: go, onAdd: () => openAddSheet(context, tab == 3 ? AddKind.lent : AddKind.expense)),
    );
  }
}

class _Nav extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onAdd;
  const _Nav({required this.tab, required this.onTab, required this.onAdd});

  Widget item(int i, IconData icon, String label) {
    final on = tab == i;
    return Expanded(
      child: InkWell(
        onTap: () => onTab(i),
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 23, color: on ? Colors.white : C.navMute),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 11, color: on ? Colors.white : C.navMute, fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: C.nav, border: Border(top: BorderSide(color: C.line))),
        child: SafeArea(
          top: false,
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            item(0, Icons.home_outlined, 'Home'),
            item(1, Icons.south_rounded, 'Income'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Semantics(
                button: true,
                label: 'Add',
                child: Material(
                  color: C.green,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: onAdd,
                    child: const SizedBox(width: 56, height: 56, child: Icon(Icons.add_rounded, size: 30, color: C.greenInk)),
                  ),
                ),
              ),
            ),
            item(2, Icons.north_rounded, 'Expenses'),
            item(3, Icons.swap_horiz_rounded, 'Loans'),
          ]),
        ),
      );
}

/// Shown on a tab when the month has no budget yet.
class NoMonth extends StatelessWidget {
  const NoMonth({super.key});
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final prev = s.months.keys.where((k) => k.compareTo(s.cur) < 0).toList()..sort();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Cardy(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('No budget for ${monthLabel(s.cur)} yet', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            prev.isEmpty ? 'Start it with the default categories.' : 'Start it from ${monthLabel(prev.last)}: same income and expenses, nothing ticked.',
            style: muteS,
          ),
          const SizedBox(height: 16),
          PrimaryButton(prev.isEmpty ? 'Start ${monthShort(s.cur)}' : 'Start from ${monthShort(prev.last)}', () => s.startMonth()),
        ]),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const HomeScreen({super.key, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final m = s.month;
    final head = Head(
      caption: 'Budget',
      title: monthLabel(s.cur),
      actions: [
        SqButton(Icons.chevron_left_rounded, 'Previous month', () => s.setMonth(shiftMonth(s.cur, -1))),
        SqButton(Icons.chevron_right_rounded, 'Next month', () => s.setMonth(shiftMonth(s.cur, 1))),
      ],
    );
    if (m == null) {
      return ListView(children: [head, const NoMonth()]);
    }
    final t = totals(m);
    final lo = lentOut(s.loans, s.cur);
    final owed = owedBack(s.loans, s.cur);
    final moneyLeft = t.inc + t.back - t.spent - lo;
    final leftNow = t.got + t.back - t.spent - lo;
    final cats = categories(m);
    final owe = loansOf(s.loans, 'owe');
    final lent = loansOf(s.loans, 'lent');
    int sumAmt(List<Map<String, dynamic>> l) => l.fold(0, (a, x) => a + amt(x['amt']));
    int sumLeft(List<Map<String, dynamic>> l) => l.fold(0, (a, x) => a + (leftOf(x) > 0 ? leftOf(x) : 0));
    final balColor = t.bal >= 0 ? C.green : C.red;

    return RefreshIndicator(
      color: C.green,
      onRefresh: () => s.refresh(),
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        head,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            Cardy(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.bal >= 0 ? 'Surplus (left over)' : 'Shortfall (over budget)', style: const TextStyle(fontSize: 12, color: C.mute)),
                const SizedBox(height: 4),
                Money(t.bal, size: 32, color: balColor, sign: true),
                if (owed > 0) ...[
                  const SizedBox(height: 2),
                  Text.rich(TextSpan(style: const TextStyle(fontSize: 12, color: C.mute), children: [
                    const TextSpan(text: 'With lent money back '),
                    TextSpan(
                      text: '${signed(t.bal + owed)} BDT',
                      style: TextStyle(fontWeight: FontWeight.w600, color: t.bal + owed >= 0 ? C.green : C.red),
                    ),
                  ])),
                ],
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _Tile('Total income', t.inc, C.green, () => onTab(1))),
                  const SizedBox(width: 10),
                  Expanded(child: _Tile('Total expenses', t.exp, C.red, () => onTab(2))),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            Cardy(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Expanded(child: Text('Expenses by category', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                  GestureDetector(onTap: () => onTab(2), child: const Text('See all', style: TextStyle(fontSize: 12, color: C.mute))),
                ]),
                const SizedBox(height: 12),
                SplitBar([for (final c in cats) (c.plan, Color(c.color))]),
                const SizedBox(height: 10),
                if (cats.isEmpty) const Text('No expenses yet.', style: muteS),
                for (final c in cats)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3.5),
                    child: Row(children: [
                      Dot(Color(c.color)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(c.name, style: const TextStyle(fontSize: 13))),
                      SizedBox(
                        width: 40,
                        child: Text(t.exp > 0 ? '${(c.plan * 100 / t.exp).round()}%' : '0%', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, color: C.mute)),
                      ),
                      SizedBox(
                        width: 84,
                        child: Text(bd(c.real > c.plan ? c.real : c.plan),
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.over > 0 ? C.red : null)),
                      ),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            Cardy(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                Expanded(child: _Stat('Money left', moneyLeft)),
                Expanded(child: _Stat('Money left till now', leftNow)),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _LoanTile('I borrowed', sumAmt(owe), '${bd(sumLeft(owe))} left to pay', C.red, () => onTab(3))),
              const SizedBox(width: 10),
              Expanded(child: _LoanTile('I lent', sumAmt(lent), '${bd(sumLeft(lent))} still to get back', C.green, () => onTab(3))),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final VoidCallback onTap;
  const _Tile(this.label, this.value, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => Material(
        color: C.tile,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 11, color: C.mute)),
              const SizedBox(height: 2),
              Money(value, color: color),
            ]),
          ),
        ),
      );
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;
  const _Stat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: C.mute)),
        const SizedBox(height: 2),
        Money(value, color: value >= 0 ? C.green : C.red),
      ]);
}

class _LoanTile extends StatelessWidget {
  final String label, sub;
  final int value;
  final Color color;
  final VoidCallback onTap;
  const _LoanTile(this.label, this.value, this.sub, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => Cardy(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: C.mute)),
          const SizedBox(height: 2),
          Money(value, size: 16, color: color),
          const SizedBox(height: 2),
          Text(sub, style: const TextStyle(fontSize: 11, color: C.mute)),
        ]),
      );
}

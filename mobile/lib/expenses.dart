import 'package:flutter/material.dart';

import 'add_sheet.dart';
import 'calc.dart';
import 'main.dart';
import 'theme.dart';
import 'util.dart';

Color _tint(Color c) => Color.lerp(C.bg, c, 0.22)!;

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final m = s.month;
    final head = Head(caption: monthLabel(s.cur), title: 'Expenses');
    if (m == null) return ListView(children: [head, const NoMonth()]);
    final t = totals(m);
    final cats = categories(m);
    final real = t.spent + t.left;

    return RefreshIndicator(
      color: C.green,
      onRefresh: () => s.refresh(),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        head,
        Cardy(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Total budget', style: TextStyle(fontSize: 11, color: C.mute)),
                  Money(t.exp, size: 22, color: C.red),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Text('Still to pay', style: TextStyle(fontSize: 11, color: C.mute)),
                Money(t.left, size: 15, color: C.red),
              ]),
            ]),
            const SizedBox(height: 12),
            SplitBar([for (final c in cats) (c.plan, Color(c.color))]),
          ]),
        ),
        const SizedBox(height: 10),
        if (cats.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('No expenses yet. Tap + to add.', style: muteS)),
        for (final c in cats) ...[
          Cardy(
            padding: const EdgeInsets.all(14),
            border: c.over > 0 ? C.redLine : null,
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CategoryScreen(c.name))),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: _tint(Color(c.color)), borderRadius: BorderRadius.circular(10)),
                child: Center(child: Dot(Color(c.color), size: 12)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text('${c.items.length} ${c.items.length == 1 ? 'item' : 'items'} · ${t.exp > 0 ? (c.plan * 100 / t.exp).round() : 0}%',
                      style: const TextStyle(fontSize: 12, color: C.mute)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (c.over > 0) ...[
                  Text(bd(c.real), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.red)),
                  OverTag(c.over),
                ] else
                  Text(bd(c.plan), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, size: 20, color: C.navMute),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Expanded(child: Text('Total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
            if (real > t.exp)
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(bd(t.exp), style: const TextStyle(fontSize: 12, color: C.mute, decoration: TextDecoration.lineThrough)),
                  const SizedBox(width: 6),
                  Text('${bd(real)} BDT', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.red)),
                ]),
                Text('+${bd(real - t.exp)} over budget', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: C.redSoft)),
              ])
            else
              Text('${bd(t.exp)} BDT', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }
}

class CategoryScreen extends StatelessWidget {
  final String name;
  const CategoryScreen(this.name, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final m = s.month;
    final cs = m == null ? <CatSum>[] : categories(m).where((c) => c.name == name).toList();
    final t = m == null ? null : totals(m);
    final c = cs.isEmpty ? null : cs.first;
    final color = c == null ? C.mute : Color(c.color);

    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Head(
            caption: 'Expenses · ${monthLabel(s.cur)}',
            title: name,
            titleLead: Dot(color, size: 10),
            leading: SqButton(Icons.chevron_left_rounded, 'Back to expenses', () => Navigator.pop(context)),
          ),
          if (c == null || m == null)
            const Text('Nothing in this category any more.', style: muteS)
          else ...[
            Cardy(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Spent', style: TextStyle(fontSize: 11, color: C.mute)),
                      Money(c.items.fold<int>(0, (a, e) => a + (e['paid'] == true ? costOf(m, e) : logged(e))), size: 24, color: c.over > 0 ? C.red : C.ink),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    const Text('Budget', style: TextStyle(fontSize: 11, color: C.mute)),
                    Money(c.plan, size: 15),
                  ]),
                ]),
                const SizedBox(height: 12),
                Progress(c.plan > 0 ? c.real / c.plan : 0, color: c.over > 0 ? C.red : color),
                const SizedBox(height: 8),
                Text(
                  '${c.over > 0 ? '${bd(c.over)} BDT over budget · ' : ''}${t != null && t.exp > 0 ? (c.plan * 100 / t.exp).round() : 0}% of all expenses',
                  style: TextStyle(fontSize: 12, color: c.over > 0 ? C.redSoft : C.mute, fontWeight: FontWeight.w600),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Cardy(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (var i = 0; i < c.items.length; i++) ExpenseRow(c.items[i], color: color, last: i == c.items.length - 1),
              ]),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFC4C4CA),
                side: const BorderSide(color: C.chip),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => openAddSheet(context, AddKind.expense, category: name),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text('Add item to $name', style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ),
    );
  }
}

class ExpenseRow extends StatelessWidget {
  final Map<String, dynamic> e;
  final Color color;
  final bool last;
  const ExpenseRow(this.e, {super.key, required this.color, required this.last});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final m = s.month!;
    final paid = e['paid'] == true;
    final plan = amt(e['amt']);
    final real = costOf(m, e);
    final over = real - plan;
    final lg = logged(e);
    return Container(
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: C.rowLine))),
      child: Row(children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => togglePaid(context, e),
          child: Padding(padding: const EdgeInsets.fromLTRB(0, 10, 12, 10), child: TickBox(paid, color: color)),
        ),
        Expanded(
          child: InkWell(
            onTap: () => openExpense(context, '${e['id']}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e['name']}', style: const TextStyle(fontSize: 15)),
                    if (subsOf(e).isNotEmpty) Text('${subsOf(e).length} entries', style: const TextStyle(fontSize: 11, color: C.mute)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(bd(over > 0 ? real : (paid ? plan : (lg > 0 ? lg : plan))),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: over > 0 ? C.red : null)),
                  Text(
                    over > 0 ? '+${bd(over)} over · plan ${bd(plan)}' : (!paid && lg > 0 ? 'of ${bd(plan)}' : 'plan ${bd(plan)}'),
                    style: TextStyle(fontSize: 11, color: over > 0 ? C.redSoft : C.mute),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Tick (asks where the money came from, like the web app) or untick an expense.
Future<void> togglePaid(BuildContext context, Map<String, dynamic> e) async {
  final s = StoreScope.read(context);
  final m = s.month;
  if (m == null) return;
  final id = '${e['id']}';
  if (e['paid'] == true) {
    final linked = e['loan'] != null;
    if (await ask(context, 'Mark this expense as not paid?',
        linked ? '${e['name']}\nThis month’s repayment(s) are removed from “I borrowed”.' : '${e['name']}', 'Yes, untick',
        danger: true)) {
      await s.setPaid(id, false);
    }
    return;
  }
  final need = unfunded(m, e);
  if (need <= 0) {
    if (await ask(context, 'Mark this expense as paid?', '${e['name']}', 'Yes, tick it')) await s.setPaid(id, true);
    return;
  }
  if (!context.mounted) return;
  final pick = await pickSource(context, m, '${e['name']}', need);
  if (pick == null) return;
  await s.setPaid(id, true, fromIncome: pick.$1, a: pick.$2);
}

/// "Where did the money come from?" Returns (income id or null for none, amount).
Future<(String?, int)?> pickSource(BuildContext context, Map<String, dynamic> m, String name, int need) {
  final rows = incomeOf(m);
  Map<String, dynamic>? best;
  for (final x in rows) {
    if (room(x) >= need) {
      best = x;
      break;
    }
  }
  best ??= rows.isEmpty ? null : rows.reduce((a, b) => room(a) >= room(b) ? a : b);
  String? sel = best == null ? null : '${best['id']}';
  final a = TextEditingController(text: '$need');
  return sheet<(String?, int)>(context, 'Where did the money come from?', (c) {
    return StatefulBuilder(builder: (c, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text.rich(TextSpan(style: muteS, children: [
          TextSpan(text: '“$name” still needs '),
          TextSpan(text: bd(need), style: const TextStyle(color: C.ink, fontWeight: FontWeight.w700)),
          const TextSpan(text: ' BDT from your income.'),
        ])),
        const SizedBox(height: 8),
        if (rows.isEmpty) const Text('No income rows yet.', style: muteS),
        for (final x in rows)
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            activeColor: C.green,
            value: '${x['id']}',
            groupValue: sel,
            onChanged: (v) => set(() => sel = v),
            title: Text('${x['name']}${isBack(x) ? ' (got back)' : ''}'),
            secondary: Text('${bd(room(x))} free', style: TextStyle(color: room(x) < need ? C.red : C.mute, fontSize: 13)),
          ),
        const SizedBox(height: 8),
        TextField(controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount from it (BDT)')),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: GhostButton('Just tick it', () => Navigator.pop(c, (null, 0)))),
          const SizedBox(width: 10),
          Expanded(
            child: PrimaryButton('Tick it', () {
              final v = parseAmt(a.text);
              Navigator.pop(c, (sel, sel == null ? 0 : v));
            }),
          ),
        ]),
      ]);
    });
  });
}

void openExpense(BuildContext context, String id) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => ExpenseDetail(id),
  );
}

/// One expense: its entries grouped by the day they were paid (each day can be
/// collapsed), add an entry, edit or delete the expense.
class ExpenseDetail extends StatefulWidget {
  final String id;
  const ExpenseDetail(this.id, {super.key});
  @override
  State<ExpenseDetail> createState() => _ExpenseDetailState();
}

class _ExpenseDetailState extends State<ExpenseDetail> {
  final shut = <String>{};
  final n = TextEditingController();
  final a = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final m = s.month;
    final found = m == null ? <Map<String, dynamic>>[] : expensesOf(m).where((x) => x['id'] == widget.id).toList();
    if (m == null || found.isEmpty) {
      return const Padding(padding: EdgeInsets.all(24), child: Text('This expense was removed.', style: muteS));
    }
    final e = found.first;
    final subs = subsOf(e);
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final sub in subs) {
      final p = sub['pay'];
      final d = p is Map && okDay(p['date']) ? p['date'] as String : '';
      groups.putIfAbsent(d, () => []).add(sub);
    }
    final days = groups.keys.toList()..sort();
    final plan = amt(e['amt']);
    final lg = logged(e);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFF4A4A50), borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text('${e['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
            IconButton(tooltip: 'Edit', onPressed: () => editExpenseSheet(context, e), icon: const Icon(Icons.edit_outlined, color: C.mute)),
          ]),
          Text(
            'Plan ${bd(plan)} · logged ${bd(lg)}${lg > plan ? ' · +${bd(lg - plan)} over' : ''}${e['paid'] == true ? ' · paid' : ''}',
            style: TextStyle(color: lg > plan ? C.redSoft : C.mute, fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (subs.isEmpty) const Text('No entries yet.', style: muteS),
          for (final d in days) ...[
            if (days.length > 1 || d.isNotEmpty)
              Material(
                color: C.line,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => shut.contains(d) ? shut.remove(d) : shut.add(d)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: Row(children: [
                      Text(d.isEmpty ? 'No date' : fmtDay(d), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: C.mute)),
                      const SizedBox(width: 6),
                      Text('${groups[d]!.length}', style: const TextStyle(fontSize: 11, color: C.mute)),
                      const Spacer(),
                      Text('${bd(groups[d]!.fold<int>(0, (t, x) => t + amt(x['a'])))} BDT',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Icon(shut.contains(d) ? Icons.chevron_right_rounded : Icons.expand_more_rounded, size: 18, color: C.mute),
                    ]),
                  ),
                ),
              ),
            if (!shut.contains(d))
              for (final sub in groups[d]!)
                Container(
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.rowLine))),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(
                      child: Text('${sub['n']}',
                          style: TextStyle(
                              fontSize: 14, color: sub['d'] == true ? C.mute : C.ink, decoration: sub['d'] == true ? TextDecoration.lineThrough : null)),
                    ),
                    Text(bd(amt(sub['a'])), style: const TextStyle(fontSize: 14, color: C.mute)),
                    IconButton(
                      tooltip: 'Delete entry',
                      icon: const Icon(Icons.close_rounded, size: 18, color: C.mute),
                      onPressed: () async {
                        if (await ask(context, 'Delete this entry from “${e['name']}”?', '${sub['n']} · ${bd(amt(sub['a']))} BDT', 'Yes, delete',
                            danger: true)) {
                          await s.deleteEntry('${e['id']}', '${sub['id']}');
                        }
                      },
                    ),
                  ]),
                ),
            const SizedBox(height: 6),
          ],
          const SizedBox(height: 10),
          const Text('Log a spend (dated today)', style: TextStyle(fontSize: 12, color: C.mute)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(flex: 3, child: TextField(controller: n, decoration: const InputDecoration(hintText: 'What did you spend on?'))),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: TextField(controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Amount'))),
          ]),
          const SizedBox(height: 10),
          PrimaryButton('Add entry', () async {
            final name = n.text.trim(), v = parseAmt(a.text);
            if (name.isEmpty || v <= 0) return;
            if (await s.addEntry('${e['id']}', name, v)) {
              n.clear();
              a.clear();
            }
          }),
          const SizedBox(height: 10),
          GhostButton(e['paid'] == true ? 'Mark as not paid' : 'Mark as paid', () => togglePaid(context, e)),
        ]),
      ),
    );
  }
}

void editExpenseSheet(BuildContext context, Map<String, dynamic> e) {
  final s = StoreScope.read(context);
  final m = s.month;
  if (m == null) return;
  final name = TextEditingController(text: '${e['name']}');
  final a = TextEditingController(text: '${amt(e['amt'])}');
  var cat = '${e['cat']}';
  final cats = catsOf(m).map((c) => '${c['name']}').toList();
  if (!cats.contains(cat)) cats.add(cat);
  sheet<void>(context, 'Edit expense', (c) {
    return StatefulBuilder(builder: (c, set) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
        const SizedBox(height: 12),
        TextField(controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Planned amount (BDT)')),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final k in cats)
            ChoiceChip(
              label: Text(k),
              selected: cat == k,
              onSelected: (_) => set(() => cat = k),
              selectedColor: C.tile,
              side: BorderSide(color: cat == k ? C.green : C.chip),
              showCheckmark: false,
            ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: GhostButton('Delete', () async {
              final n = subsOf(e).length;
              if (await ask(c, 'Delete “${e['name']}”?', n > 0 ? 'It has $n logged spend(s).' : '${bd(amt(e['amt']))} BDT', 'Delete', danger: true)) {
                await s.deleteExpense('${e['id']}');
                if (c.mounted) Navigator.pop(c);
              }
            }, color: C.red),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PrimaryButton('Save', () async {
              final n = name.text.trim();
              if (n.isEmpty) return;
              await s.editExpense('${e['id']}', n, parseAmt(a.text), cat);
              if (c.mounted) Navigator.pop(c);
            }),
          ),
        ]),
      ]);
    });
  });
}

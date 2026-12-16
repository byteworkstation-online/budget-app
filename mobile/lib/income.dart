import 'package:flutter/material.dart';

import 'calc.dart';
import 'main.dart';
import 'theme.dart';
import 'util.dart';

class IncomeScreen extends StatelessWidget {
  const IncomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final m = s.month;
    final head = Head(caption: monthLabel(s.cur), title: 'Income');
    if (m == null) return ListView(children: [head, const NoMonth()]);
    final t = totals(m);
    final rows = incomeOf(m).where((x) => !isBack(x)).toList();
    final back = incomeOf(m).where(isBack).toList();
    final lo = lentOut(s.loans, s.cur);

    return RefreshIndicator(
      color: C.green,
      onRefresh: () => s.refresh(),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 0), child: head),
        Cardy(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Total income', style: TextStyle(fontSize: 11, color: C.mute)),
                  Money(t.inc, size: 22, color: C.green),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Text('Received', style: TextStyle(fontSize: 11, color: C.mute)),
                Money(t.got, size: 15, color: C.green),
              ]),
            ]),
            const SizedBox(height: 10),
            Progress(t.inc > 0 ? t.got / t.inc : 0),
            const SizedBox(height: 4),
            if (rows.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Text('No income yet. Tap + to add.', style: muteS)),
            for (var i = 0; i < rows.length; i++) _IncomeRow(rows[i], last: i == rows.length - 1),
          ]),
        ),
        if (back.isNotEmpty) ...[
          const SizedBox(height: 10),
          Cardy(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Got back from lent money', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const Text('Not income, can pay expenses', style: TextStyle(fontSize: 11, color: C.mute)),
              for (var i = 0; i < back.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: i == back.length - 1 ? null : const Border(bottom: BorderSide(color: C.rowLine))),
                  child: InkWell(
                    onTap: () => showAllocations(context, back[i]),
                    child: Row(children: [
                      Expanded(child: Text('${back[i]['name']}', style: const TextStyle(fontSize: 14, color: C.mute))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(6)),
                        child: const Text('paid back', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFC4C4CA))),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 76,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(bd(amt(back[i]['amt'])), style: const TextStyle(fontSize: 14)),
                          if (logged(back[i]) > 0) Text(bd(logged(back[i])), style: const TextStyle(fontSize: 11, color: C.mute)),
                        ]),
                      ),
                    ]),
                  ),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 10),
        Cardy(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(children: [
            _Line('Total', t.inc),
            if (t.back > 0) _Line('Got back from lent money', t.back),
            _Line('Total expense till now', t.spent, color: C.red),
            if (lo > 0) _Line('Lent out, not back yet', lo, color: C.red),
            _Line('Money left', t.inc + t.back - t.spent - lo, color: C.green, auto: true),
            _Line('Money left till now', t.got + t.back - t.spent - lo, color: C.green, auto: true),
          ]),
        ),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final int value;
  final Color? color;
  final bool auto;
  const _Line(this.label, this.value, {this.color, this.auto = false});
  @override
  Widget build(BuildContext context) {
    final c = auto ? (value >= 0 ? C.green : C.red) : color;
    final st = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [Expanded(child: Text(label, style: st)), Text('${bd(value)} BDT', style: st)]),
    );
  }
}

class _IncomeRow extends StatelessWidget {
  final Map<String, dynamic> x;
  final bool last;
  const _IncomeRow(this.x, {required this.last});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final got = x['got'] == true;
    final used = logged(x);
    final a = amt(x['amt']);
    return Container(
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: C.rowLine))),
      child: Row(children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            final ok = await ask(context, got ? 'Mark this income as not received?' : 'Mark this income as received?', '${x['name']}',
                got ? 'Yes, untick' : 'Yes, tick it',
                danger: got);
            if (ok) s.setGot('${x['id']}', !got);
          },
          child: Padding(padding: const EdgeInsets.fromLTRB(0, 12, 12, 12), child: TickBox(got)),
        ),
        Expanded(
          child: InkWell(
            onTap: () => editIncomeSheet(context, x),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Expanded(
                  child: Text('${x['name']}',
                      style: TextStyle(fontSize: 15, color: got ? C.mute : C.ink, decoration: got ? TextDecoration.lineThrough : null)),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(bd(a), style: TextStyle(fontSize: 15, fontWeight: got ? FontWeight.w400 : FontWeight.w600, color: got ? C.mute : C.ink)),
                  if (used > 0) Text('used ${bd(used)}', style: TextStyle(fontSize: 11, color: used > a ? C.red : C.mute)),
                ]),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// What an income row has paid for (its allocations).
void showAllocations(BuildContext context, Map<String, dynamic> x) {
  final subs = subsOf(x);
  sheet<void>(context, '${x['name']}', (c) {
    final s = StoreScope.of(c);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${bd(amt(x['amt']))} BDT · used ${bd(logged(x))} · free ${bd(room(x))}', style: muteS),
      const SizedBox(height: 10),
      if (subs.isEmpty) const Text('Nothing paid from this yet.', style: muteS),
      for (final sub in subs)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${sub['n']}', style: const TextStyle(fontSize: 14)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(bd(amt(sub['a'])), style: const TextStyle(color: C.mute)),
            IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.close_rounded, size: 18, color: C.mute),
              onPressed: () async {
                if (await ask(c, 'Delete this entry from “${x['name']}”?', '${sub['n']} · ${bd(amt(sub['a']))} BDT', 'Yes, delete', danger: true)) {
                  await s.deleteEntry('${x['id']}', '${sub['id']}');
                  if (c.mounted) Navigator.pop(c);
                }
              },
            ),
          ]),
        ),
    ]);
  });
}

void editIncomeSheet(BuildContext context, Map<String, dynamic> x) {
  final name = TextEditingController(text: '${x['name']}');
  final a = TextEditingController(text: '${amt(x['amt'])}');
  sheet<void>(context, 'Edit income', (c) {
    final s = StoreScope.of(c);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
      const SizedBox(height: 12),
      TextField(controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (BDT)')),
      const SizedBox(height: 12),
      if (subsOf(x).isNotEmpty)
        TextButton(
          onPressed: () {
            Navigator.pop(c);
            showAllocations(context, x);
          },
          child: Text('Paid from this: ${subsOf(x).length} item(s), ${bd(logged(x))} BDT', style: const TextStyle(color: C.green)),
        ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: GhostButton('Delete', () async {
            final n = subsOf(x).length;
            if (await ask(c, 'Delete “${x['name']}”?', n > 0 ? 'It has $n logged item(s).' : '${bd(amt(x['amt']))} BDT', 'Delete', danger: true)) {
              await s.deleteIncome('${x['id']}');
              if (c.mounted) Navigator.pop(c);
            }
          }, color: C.red),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: PrimaryButton('Save', () async {
            final n = name.text.trim();
            if (n.isEmpty) return;
            await s.editIncome('${x['id']}', n, parseAmt(a.text));
            if (c.mounted) Navigator.pop(c);
          }),
        ),
      ]),
    ]);
  });
}

import 'package:flutter/material.dart';

import 'add_sheet.dart';
import 'calc.dart';
import 'main.dart';
import 'theme.dart';
import 'util.dart';

class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});
  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  String dir = 'owe';
  bool showSettled = false;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final lent = dir == 'lent';
    final all = loansOf(s.loans, dir);
    final active = all.where((l) => leftOf(l) > 0).toList();
    final settled = all.where((l) => leftOf(l) <= 0).toList();
    final total = all.fold<int>(0, (a, l) => a + amt(l['amt']));
    final left = active.fold<int>(0, (a, l) => a + leftOf(l));
    final color = lent ? C.green : C.red;

    Widget seg(String d, String label) {
      final on = dir == d;
      return Expanded(
        child: Material(
          color: on ? const Color(0xFFE9E9EC) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => dir = d),
            child: SizedBox(
              height: 42,
              child: Center(child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? C.bg : const Color(0xFFC4C4CA)))),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: C.green,
      onRefresh: () => s.refresh(),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Head(caption: 'Money between people', title: 'Loans', actions: [
          SizedBox(
            height: 40,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: C.ink,
                backgroundColor: C.card,
                side: const BorderSide(color: C.line),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => openAddSheet(context, lent ? AddKind.lent : AddKind.borrowed),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: C.card, border: Border.all(color: C.line), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [seg('owe', 'I borrowed'), const SizedBox(width: 4), seg('lent', 'I lent')]),
        ),
        const SizedBox(height: 10),
        Cardy(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lent ? 'Money I will get back' : 'Money I have to pay back', style: const TextStyle(fontSize: 12, color: C.mute)),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: Text(lent ? 'Total lent' : 'Total borrowed', style: const TextStyle(fontSize: 13))),
              Money(total, size: 24, color: color),
            ]),
            const SizedBox(height: 2),
            Text(lent ? '${bd(left)} still to get back' : '${bd(left)} left to pay', style: const TextStyle(fontSize: 12, color: C.mute)),
          ]),
        ),
        const SizedBox(height: 10),
        if (active.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(lent ? 'Nothing lent. Add money you lent with “Add”.' : 'Nothing borrowed. Add money you borrowed with “Add”.', style: muteS),
          ),
        for (final l in active) ...[_LoanCard(l, color: color), const SizedBox(height: 10)],
        if (settled.isNotEmpty) ...[
          InkWell(
            onTap: () => setState(() => showSettled = !showSettled),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(children: [
                Icon(showSettled ? Icons.expand_more_rounded : Icons.chevron_right_rounded, size: 18, color: C.mute),
                const SizedBox(width: 4),
                Text('Settled (${settled.length})', style: const TextStyle(fontSize: 13, color: C.mute)),
              ]),
            ),
          ),
          if (showSettled) for (final l in settled) ...[const SizedBox(height: 6), _LoanCard(l, color: color)],
        ],
      ]),
    );
  }
}

class _LoanCard extends StatelessWidget {
  final Map<String, dynamic> l;
  final Color color;
  const _LoanCard(this.l, {required this.color});

  @override
  Widget build(BuildContext context) {
    final lent = l['dir'] == 'lent';
    final a = amt(l['amt']);
    final paid = paidOf(l);
    final left = leftOf(l);
    final done = left <= 0;
    final date = okDay(l['date']) ? fmtDay(l['date'] as String) : '';
    final from = lent ? fromLabel(l['from']) : '';
    return Cardy(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => openLoan(context, '${l['id']}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Expanded(child: Text('${l['person']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
          if (done)
            const Text('✓ Settled', style: TextStyle(fontSize: 13, color: C.mute))
          else ...[
            Text(lent ? 'still to get ' : 'left to pay ', style: const TextStyle(fontSize: 11, color: C.mute)),
            Text(bd(left), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color)),
          ],
        ]),
        const SizedBox(height: 3),
        Text(
          [
            '${lent ? 'Lent' : 'Borrowed'} ${bd(a)}',
            if (date.isNotEmpty) date,
            if (paid > 0) '${lent ? 'got back' : 'paid back'} ${bd(paid)}',
            if (from.isNotEmpty) from,
          ].join(' · '),
          style: const TextStyle(fontSize: 12, color: C.mute),
        ),
        const SizedBox(height: 9),
        Progress(a > 0 ? paid / a : 0, color: color, height: 5),
      ]),
    );
  }
}

String fromLabel(dynamic f) {
  if (f is String && RegExp(r'^\d{4}-\d{2}$').hasMatch(f)) return 'from ${monthLabel(f)} income';
  if (f == 'other') return 'from savings / other';
  return '';
}

void openLoan(BuildContext context, String id) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => LoanDetail(id),
  );
}

/// One loan: its payments, add a payment, and (for lent money) which money it came from.
class LoanDetail extends StatefulWidget {
  final String id;
  const LoanDetail(this.id, {super.key});
  @override
  State<LoanDetail> createState() => _LoanDetailState();
}

class _LoanDetailState extends State<LoanDetail> {
  final a = TextEditingController();
  final note = TextEditingController();
  String date = today();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final found = objs(s.loans).where((x) => x['id'] == widget.id).toList();
    if (found.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Text('This record was removed.', style: muteS));
    final l = found.first;
    final lent = l['dir'] == 'lent';
    final left = leftOf(l);
    final pays = objs(l['pays']);
    final months = {...s.months.keys, ymNow(), if (l['from'] is String && l['from'] != 'other') l['from'] as String}.toList()..sort((p, q) => q.compareTo(p));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFF4A4A50), borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          Text('${l['person']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            '${lent ? 'Lent' : 'Borrowed'} ${bd(amt(l['amt']))} BDT${okDay(l['date']) ? ' on ${fmtDay(l['date'] as String)}' : ''}'
            '${'${l['note'] ?? ''}'.isNotEmpty ? ' · ${l['note']}' : ''}',
            style: muteS,
          ),
          const SizedBox(height: 4),
          Text(left > 0 ? '${lent ? 'Still to get' : 'Left to pay'}: ${bd(left)} BDT' : '✓ Settled',
              style: TextStyle(fontWeight: FontWeight.w700, color: left > 0 ? (lent ? C.green : C.red) : C.mute)),
          if (lent) ...[
            const SizedBox(height: 12),
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Lent from', contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 4)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: (l['from'] is String && (months.contains(l['from']) || l['from'] == 'other')) ? l['from'] as String : null,
                  hint: const Text('From where? (not set)', style: muteS),
                  dropdownColor: C.card,
                  items: [
                    for (final k in months) DropdownMenuItem(value: k, child: Text('${monthLabel(k)} income')),
                    const DropdownMenuItem(value: 'other', child: Text('Savings / other')),
                  ],
                  onChanged: (v) {
                    if (v != null) s.setLentFrom('${l['id']}', v);
                  },
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(lent ? 'Money received' : 'Repayments', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          if (pays.isEmpty) const Padding(padding: EdgeInsets.only(top: 6), child: Text('None yet.', style: muteS)),
          for (final p in pays.reversed)
            Container(
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.rowLine))),
              child: Row(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(okDay(p['date']) ? fmtDay(p['date'] as String) : '${p['date']}', style: const TextStyle(fontSize: 14)),
                      if ('${p['note'] ?? ''}'.isNotEmpty) Text('${p['note']}', style: const TextStyle(fontSize: 12, color: C.mute)),
                    ]),
                  ),
                ),
                Text(bd(amt(p['a'])), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                IconButton(
                  tooltip: 'Remove payment',
                  icon: const Icon(Icons.close_rounded, size: 18, color: C.mute),
                  onPressed: () async {
                    if (await ask(context, 'Remove this payment?', '${l['person']} · ${bd(amt(p['a']))} on ${okDay(p['date']) ? fmtDay(p['date'] as String) : p['date']}',
                        'Remove',
                        danger: true)) {
                      await s.deleteLoanPay('${l['id']}', '${p['id']}');
                    }
                  },
                ),
              ]),
            ),
          const SizedBox(height: 16),
          Text(lent ? 'Add money received' : 'Add repayment', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: a,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'Amount', hintText: left > 0 ? bd(left) : null),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: C.ink,
                  side: const BorderSide(color: Color(0xFF333338)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  final p = date.split('-').map(int.parse).toList();
                  final d = await showDatePicker(
                    context: context,
                    initialDate: DateTime(p[0], p[1], p[2]),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setState(() => date = dayOf(d));
                },
                child: Text(fmtDay(date)),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Note (optional)')),
          const SizedBox(height: 12),
          PrimaryButton(lent ? 'Add money received' : 'Add repayment', () async {
            final v = parseAmt(a.text);
            if (v <= 0) return;
            if (v > left && left > 0) {
              if (!await ask(context, 'That is more than what’s left (${bd(left)}). Save anyway?', '${l['person']} · ${bd(v)}', 'Save anyway', danger: true)) {
                return;
              }
            }
            if (await s.addLoanPay('${l['id']}', v, date, note: note.text.trim())) {
              a.clear();
              note.clear();
            }
          }),
        ]),
      ),
    );
  }
}

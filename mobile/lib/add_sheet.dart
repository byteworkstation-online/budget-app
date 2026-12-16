import 'package:flutter/material.dart';

import 'calc.dart';
import 'main.dart';
import 'store.dart';
import 'theme.dart';
import 'util.dart';

enum AddKind { expense, income, lent, borrowed }

/// The "+" sheet from the design: add an expense, income, money lent or money borrowed.
void openAddSheet(BuildContext context, AddKind kind, {String? category}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => AddSheet(kind: kind, category: category),
  );
}

class AddSheet extends StatefulWidget {
  final AddKind kind;
  final String? category;
  const AddSheet({super.key, required this.kind, this.category});
  @override
  State<AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<AddSheet> {
  late AddKind kind = widget.kind;
  final a = TextEditingController();
  final name = TextEditingController();
  final note = TextEditingController();
  String? cat;
  bool done = false;
  bool fromThisMonth = true;
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final m = s.month;
    final needsMonth = kind == AddKind.expense || kind == AddKind.income;
    final cats = m == null ? <Map<String, dynamic>>[] : catsOf(m);
    cat ??= widget.category ?? (cats.isEmpty ? null : '${cats.first['name']}');

    Widget kindChip(AddKind k, String label) {
      final on = kind == k;
      return ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        onSelected: (_) => setState(() => kind = k),
        selectedColor: const Color(0xFFE9E9EC),
        backgroundColor: Colors.transparent,
        labelStyle: TextStyle(fontWeight: FontWeight.w600, color: on ? C.bg : const Color(0xFFC4C4CA)),
        side: BorderSide(color: on ? Colors.transparent : C.chip),
        shape: const StadiumBorder(),
      );
    }

    final who = kind == AddKind.lent || kind == AddKind.borrowed;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFF4A4A50), borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          Text(who ? 'Add to Loans' : 'Add to ${monthShort(s.cur)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            kindChip(AddKind.expense, 'Expense'),
            kindChip(AddKind.income, 'Income'),
            kindChip(AddKind.lent, 'I lent'),
            kindChip(AddKind.borrowed, 'I borrowed'),
          ]),
          const SizedBox(height: 16),
          if (needsMonth && m == null)
            Text('There is no budget for ${monthLabel(s.cur)} yet. Start it on the Home tab first.', style: muteS)
          else ...[
            const Text('Amount', style: TextStyle(fontSize: 12, color: C.mute)),
            TextField(
              controller: a,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: Colors.white),
              decoration: const InputDecoration(
                filled: false,
                suffixText: 'BDT',
                hintText: '0',
                border: UnderlineInputBorder(borderSide: BorderSide(color: C.green, width: 2)),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: C.green, width: 2)),
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: C.green, width: 2)),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: who ? (kind == AddKind.lent ? 'Lent to' : 'Borrowed from') : 'Name'),
            ),
            if (kind == AddKind.expense) ...[
              const SizedBox(height: 16),
              const Text('Category', style: TextStyle(fontSize: 12, color: C.mute)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in cats)
                  ChoiceChip(
                    avatar: Dot(Color(parseColor(c['color']))),
                    label: Text('${c['name']}'),
                    selected: cat == c['name'],
                    showCheckmark: false,
                    onSelected: (_) => setState(() => cat = '${c['name']}'),
                    selectedColor: Color.lerp(C.bg, Color(parseColor(c['color'])), 0.25),
                    backgroundColor: Colors.transparent,
                    side: BorderSide(color: cat == c['name'] ? Color(parseColor(c['color'])) : C.chip),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
              ]),
            ],
            if (kind == AddKind.expense || kind == AddKind.income)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: C.green,
                checkColor: C.greenInk,
                value: done,
                onChanged: (v) => setState(() => done = v == true),
                title: Text(kind == AddKind.expense ? 'Already paid' : 'Already received'),
              ),
            if (kind == AddKind.lent)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: C.green,
                checkColor: C.greenInk,
                value: fromThisMonth,
                onChanged: (v) => setState(() => fromThisMonth = v == true),
                title: Text('Lent from ${monthLabel(s.cur)} income'),
                subtitle: const Text('Untick if it came from savings', style: TextStyle(fontSize: 12, color: C.mute)),
              ),
            if (who) ...[
              const SizedBox(height: 8),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Note (optional)')),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: GhostButton('Cancel', () => Navigator.pop(context))),
              const SizedBox(width: 10),
              Expanded(child: PrimaryButton(saving ? 'Saving…' : 'Save', saving ? null : () => save(s))),
            ]),
          ],
        ]),
      ),
    );
  }

  Future<void> save(Store s) async {
    final v = parseAmt(a.text);
    final n = name.text.trim();
    if (v <= 0 || n.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter an amount and a name.')));
      return;
    }
    setState(() => saving = true);
    bool ok;
    switch (kind) {
      case AddKind.expense:
        ok = await s.addExpense(n, v, cat ?? 'Mine', done);
      case AddKind.income:
        ok = await s.addIncome(n, v, done);
      case AddKind.lent:
        ok = await s.addLoan('lent', n, v, fromThisMonth: fromThisMonth, note: note.text.trim());
      case AddKind.borrowed:
        ok = await s.addLoan('owe', n, v, note: note.text.trim());
    }
    if (!mounted) return;
    setState(() => saving = false);
    if (ok) Navigator.pop(context);
  }
}

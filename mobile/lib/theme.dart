import 'package:flutter/material.dart';

import 'util.dart';

/// Colours from the design (same dark look as the web app).
class C {
  static const bg = Color(0xFF121214);
  static const card = Color(0xFF1B1B1D);
  static const line = Color(0xFF2A2A2E);
  static const rowLine = Color(0xFF26262A);
  static const tile = Color(0xFF232327);
  static const nav = Color(0xFF18181B);
  static const ink = Color(0xFFE9E9EC);
  static const mute = Color(0xFF9B9BA1);
  static const navMute = Color(0xFF8C8C92);
  static const green = Color(0xFF4FD17A);
  static const greenInk = Color(0xFF0D2416);
  static const red = Color(0xFFF26763);
  static const redSoft = Color(0xFFFF8D89);
  static const redBg = Color(0xFF4A1F1F);
  static const redLine = Color(0xFF5A2B2B);
  static const chip = Color(0xFF3A3A40);
}

ThemeData appTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: base.colorScheme.copyWith(primary: C.green, onPrimary: C.greenInk, surface: C.card, error: C.red),
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    dividerColor: C.rowLine,
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: C.card, surfaceTintColor: Colors.transparent),
    dialogTheme: const DialogThemeData(backgroundColor: C.card, surfaceTintColor: Colors.transparent),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.tile,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF333338))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF333338))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.green)),
      labelStyle: const TextStyle(color: C.mute),
    ),
  );
}

const muteS = TextStyle(color: C.mute);

/// A rounded card like `.c` in the design.
class Cardy extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? border;
  final VoidCallback? onTap;
  const Cardy({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.border, this.onTap});

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border ?? C.line),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: box),
    );
  }
}

/// "79,000 BDT" with the small BDT unit.
class Money extends StatelessWidget {
  final num value;
  final double size;
  final Color? color;
  final bool sign;
  const Money(this.value, {super.key, this.size = 17, this.color, this.sign = false});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: sign ? signed(value) : bd(value), style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color)),
        TextSpan(text: ' BDT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
      ]),
    );
  }
}

class Dot extends StatelessWidget {
  final Color color;
  final double size;
  const Dot(this.color, {super.key, this.size = 8});
  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

/// Square tick box from the design.
class TickBox extends StatelessWidget {
  final bool on;
  final Color color;
  const TickBox(this.on, {super.key, this.color = C.green});
  @override
  Widget build(BuildContext context) {
    if (on) {
      return Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Icon(Icons.check_rounded, size: 16, color: color == C.green ? C.greenInk : Colors.white),
      );
    }
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFF5A5A60), width: 2)),
    );
  }
}

class OverTag extends StatelessWidget {
  final int over;
  final String suffix;
  const OverTag(this.over, {super.key, this.suffix = 'over'});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: C.redBg, borderRadius: BorderRadius.circular(6)),
        child: Text('+${bd(over)} $suffix', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: C.redSoft)),
      );
}

/// Bar split by category colour.
class SplitBar extends StatelessWidget {
  final List<(int, Color)> parts;
  final double height;
  const SplitBar(this.parts, {super.key, this.height = 10});
  @override
  Widget build(BuildContext context) {
    final total = parts.fold<int>(0, (a, p) => a + p.$1);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: total <= 0
            ? Container(color: C.line)
            : Row(children: [for (final p in parts) if (p.$1 > 0) Expanded(flex: p.$1, child: Container(color: p.$2))]),
      ),
    );
  }
}

class Progress extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const Progress(this.value, {super.key, this.color = C.green, this.height = 6});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: LinearProgressIndicator(
          value: value.isNaN ? 0 : value.clamp(0, 1).toDouble(),
          minHeight: height,
          backgroundColor: C.line,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      );
}

/// Screen title block: small caption over a big heading.
class Head extends StatelessWidget {
  final String caption, title;
  final Widget? leading;
  final List<Widget> actions;
  final Widget? titleLead;
  const Head({super.key, required this.caption, required this.title, this.leading, this.actions = const [], this.titleLead});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Row(children: [
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(caption, style: const TextStyle(fontSize: 12, color: C.mute)),
              const SizedBox(height: 2),
              Row(children: [
                if (titleLead != null) ...[titleLead!, const SizedBox(width: 8)],
                Flexible(child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
              ]),
            ]),
          ),
          for (final a in actions) ...[const SizedBox(width: 8), a],
        ]),
      );
}

/// 36px square icon button from the design.
class SqButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const SqButton(this.icon, this.label, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: C.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: C.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20, color: C.ink)),
          ),
        ),
      );
}

class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  const PrimaryButton(this.text, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 50,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: C.green,
            foregroundColor: C.greenInk,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          onPressed: onTap,
          child: Text(text),
        ),
      );
}

class GhostButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color color;
  const GhostButton(this.text, this.onTap, {super.key, this.color = C.ink});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 50,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: const BorderSide(color: C.chip),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          onPressed: onTap,
          child: Text(text),
        ),
      );
}

/// Yes/no question. Returns true when confirmed.
Future<bool> ask(BuildContext context, String title, String detail, String yes, {bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      content: Text(detail, style: const TextStyle(fontWeight: FontWeight.w600)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel', style: TextStyle(color: C.mute))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: danger ? C.red : C.green, foregroundColor: danger ? Colors.white : C.greenInk),
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return r == true;
}

/// Bottom sheet with the handle and a title, used for every form.
Future<T?> sheet<T>(BuildContext context, String title, Widget Function(BuildContext) body) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFF4A4A50), borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 14),
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          body(c),
        ]),
      ),
    ),
  );
}

int parseAmt(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

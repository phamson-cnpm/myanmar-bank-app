import 'dart:async';
import 'dart:math' as math;

import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Colours --------------------------------------------------------------------

abstract final class C {
  static const bg = Color(0xFFFFF7F2), tile = Color(0xFFFFE9DC), line = Color(0xFFF1E4DC);
  static const ink = Color(0xFF1F1613), mute = Color(0xFF6E5F58);

  /// White text is readable on [orange]. [vivid] is for icons, charts and large text.
  static const orange = Color(0xFFCF4A00), vivid = Color(0xFFF25C05), soft = Color(0xFFFFB98F);
  static const green = Color(0xFF1B7F45),
      greenBg = Color(0xFFE6F4EA),
      red = Color(0xFFB3261E),
      redBg = Color(0xFFFDECEA);
  static const dark = Color(0xFF17110E), white = Colors.white;

  static const card = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.topRight,
    colors: [Color(0xFFD04A00), Color(0xFFDD5203), Color(0xFFFF9045)],
    stops: [0, .5, 1],
  );
}

final bankTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: C.orange, primary: C.orange, surface: C.bg),
  scaffoldBackgroundColor: C.bg,
  splashFactory: InkSparkle.splashFactory,
);

// The flow, for widgets --------------------------------------------------------

class Bank extends ChangeNotifier {
  Bank(this.f) {
    f.addListener(notifyListeners);
  }
  final AppFlow f;

  @override
  void dispose() {
    f.removeListener(notifyListeners);
    super.dispose();
  }
}

class BankScope extends InheritedNotifier<Bank> {
  const BankScope({super.key, required Bank super.notifier, required super.child});
}

extension BankContext on BuildContext {
  /// Rebuilds the widget on every change.
  AppFlow get f => dependOnInheritedWidgetOfExactType<BankScope>()!.notifier!.f;

  /// For `initState` and callbacks.
  AppFlow get act => getInheritedWidgetOfExactType<BankScope>()!.notifier!.f;

  String t(String key, [Map<String, Object> args = const {}]) => text(f.lang, key, args);
}

// Text -------------------------------------------------------------------------

/// Myanmar letters stack above and below the line, so they need more room.
class Txt extends StatelessWidget {
  const Txt(this.data, {super.key, this.size = 15, this.w = FontWeight.w400, this.color, this.align, this.lines});
  const Txt.title(this.data, {super.key, this.align, this.color}) : size = 24, w = FontWeight.w700, lines = null;
  const Txt.mute(this.data, {super.key, this.size = 15, this.align})
    : w = FontWeight.w400,
      color = C.mute,
      lines = null;
  const Txt.bold(this.data, {super.key, this.size = 15, this.color, this.align, this.lines}) : w = FontWeight.w600;

  final String data;
  final double size;
  final FontWeight w;
  final Color? color;
  final TextAlign? align;
  final int? lines;

  static final _myanmar = RegExp('[\u1000-\u109F]');

  @override
  Widget build(BuildContext context) => Text(
    data,
    textAlign: align,
    maxLines: lines,
    overflow: lines == null ? null : TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      fontWeight: w,
      color: color ?? DefaultTextStyle.of(context).style.color,
      height: _myanmar.hasMatch(data) ? 1.7 : (size > 19 ? 1.28 : 1.42),
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.light = false, this.size = 21});
  final bool light;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Txt(context.t('app'), size: size, w: FontWeight.w800, color: light ? C.white : C.vivid);
}

/// Brand and language, on the screens before the app itself.
class BrandBar extends StatelessWidget {
  const BrandBar({super.key, this.light = false, this.langs = true});
  final bool light, langs;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 16, 4),
    child: SizedBox(
      height: 46,
      child: Row(
        children: [
          Expanded(child: Brand(light: light)),
          if (langs) const LangSwitch(),
        ],
      ),
    ),
  );
}

// The frame of a screen -------------------------------------------------------------

class Frame extends StatelessWidget {
  const Frame({
    super.key,
    this.title,
    this.head,
    required this.body,
    this.foot,
    this.sheet = false,
    this.tabs = false,
    this.dark = false,
    this.scroll = true,
    this.onRefresh,
    this.under,
  });

  final String? title;

  /// Behind everything, up to the edges of the phone: a camera, or colour at the top. The title on it is white.
  final Widget? under;

  /// Instead of the usual row with the back button.
  final Widget? head;
  final Widget body;
  final Widget? foot;
  final bool sheet, tabs, dark, scroll;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final f = context.f, below = MediaQuery.paddingOf(context).bottom, ink = dark ? C.white : C.ink;
    final light = dark || under != null;
    Widget middle = body;
    if (scroll) {
      middle = SingleChildScrollView(
        physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(20, 6, 20, tabs ? 110 + below : 24),
        child: SizedBox(width: double.infinity, child: body),
      );
      if (onRefresh != null) middle = RefreshIndicator(color: C.orange, onRefresh: onRefresh!, child: middle);
    }
    final page = SafeArea(
      bottom: false,
      child: Column(
        children: [
          head ??
              SizedBox(
                height: 52,
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: f.canGoBack
                          ? IconButton(
                              onPressed: context.act.back,
                              tooltip: context.t('back'),
                              icon: Icon(Icons.arrow_back_ios_new_rounded, size: 21, color: light ? C.white : C.ink),
                            )
                          : null,
                    ),
                    Expanded(
                      child: Txt.bold(
                        title ?? '',
                        size: 17,
                        align: TextAlign.center,
                        color: light ? C.white : C.ink,
                        lines: 1,
                      ),
                    ),
                    const SizedBox(width: 56),
                  ],
                ),
              ),
          Expanded(child: middle),
          if (foot != null)
            DecoratedBox(
              decoration: sheet
                  ? const BoxDecoration(
                      color: C.white,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                      boxShadow: [BoxShadow(color: Color(0x1F783C18), blurRadius: 26, offset: Offset(0, -8))],
                    )
                  : const BoxDecoration(),
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, sheet ? 16 : 10, 20, math.max(below, 8) + 10),
                child: SizedBox(width: double.infinity, child: foot),
              ),
            ),
        ],
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: dark ? C.dark : C.bg,
        // The number keyboard of the iPhone has no key that closes it: a tap beside the field does.
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: ink),
            child: tabs
                ? Stack(
                    children: [
                      Positioned.fill(child: page),
                      const Positioned(left: 0, right: 0, bottom: 0, child: BankTabs()),
                    ],
                  )
                : under == null
                ? page
                : Stack(
                    children: [
                      Positioned.fill(child: under!),
                      Positioned.fill(child: page),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class BankTabs extends StatelessWidget {
  const BankTabs({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f, below = MediaQuery.paddingOf(context).bottom;
    // A screen one level down keeps the tab it was opened from lit.
    const all = {Screen.home, Screen.statement, Screen.people, Screen.profile};
    final at = f.stack.lastWhere(all.contains, orElse: () => Screen.home);
    Widget tab(Screen s, IconData icon, String key) {
      final on = at == s, color = on ? C.orange : const Color(0xFF75665E);
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: InkResponse(
            onTap: () => context.act.tab(s),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 25, color: color),
                const SizedBox(height: 2),
                Txt(context.t(key), size: 11.5, w: FontWeight.w600, color: color, lines: 1),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 92 + below,
      child: Stack(
        children: [
          Positioned.fill(
            top: 26,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: C.white,
                border: Border(top: BorderSide(color: C.line)),
              ),
              child: Padding(
                padding: EdgeInsets.only(bottom: below),
                child: Row(
                  children: [
                    tab(Screen.home, Icons.home_outlined, 'nav_home'),
                    tab(Screen.statement, Icons.format_list_bulleted_rounded, 'nav_statement'),
                    const Expanded(child: SizedBox()),
                    tab(Screen.people, Icons.people_outline_rounded, 'nav_people'),
                    tab(Screen.profile, Icons.person_outline_rounded, 'nav_profile'),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Tooltip(
              message: context.t('scan_qr'),
              child: Material(
                color: C.vivid,
                shape: const CircleBorder(side: BorderSide(color: C.white, width: 5)),
                elevation: 4,
                shadowColor: const Color(0x66CF4A00),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.act.openQr(mine: false),
                  child: const SizedBox(
                    width: 70,
                    height: 70,
                    child: Icon(Icons.qr_code_scanner_rounded, size: 32, color: C.white),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Buttons, boxes ---------------------------------------------------------------------

class Btn extends StatelessWidget {
  const Btn(this.label, this.onTap, {super.key, this.line = false, this.plain = false, this.icon, this.on = true});
  final String label;
  final VoidCallback onTap;
  final bool line, plain, on;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final busy = context.f.busy, full = !line && !plain;
    return SizedBox(
      width: plain ? null : double.infinity,
      child: TextButton(
        onPressed: busy || !on ? null : onTap,
        style: TextButton.styleFrom(
          minimumSize: Size(48, plain ? 46 : 54),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          backgroundColor: full ? C.orange : (line ? C.white : Colors.transparent),
          foregroundColor: full ? C.white : C.orange,
          disabledBackgroundColor: full ? const Color(0xFFEBDDD4) : (line ? C.white : Colors.transparent),
          disabledForegroundColor: const Color(0xFF75665E),
          side: line ? const BorderSide(color: Color(0xFFF0B48F), width: 1.5) : BorderSide.none,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy && full)
              const Padding(
                padding: EdgeInsets.only(right: 10),
                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)),
              ),
            if (icon != null) Padding(padding: const EdgeInsets.only(right: 8), child: Icon(icon, size: 20)),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: plain ? 15 : 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Box extends StatelessWidget {
  const Box({super.key, required this.child, this.pad = EdgeInsets.zero, this.color = C.white, this.round = 16});
  final Widget child;
  final EdgeInsets pad;
  final Color color;
  final double round;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(round),
      border: Border.all(color: C.line),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: C.ink),
        child: Padding(padding: pad, child: child),
      ),
    ),
  );
}

/// Rows with a hairline between them.
class Rows extends StatelessWidget {
  const Rows(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Box(
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[if (i > 0) const Divider(height: 1, thickness: 1, color: C.line), c],
      ],
    ),
  );
}

class KeyValue extends StatelessWidget {
  const KeyValue(this.name, this.value, {super.key});
  final String name;
  final String? value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 4, child: Txt.mute(name)),
        const SizedBox(width: 14),
        Expanded(
          flex: 5,
          child: value == null
              ? Txt.mute(context.t('no_data'), align: TextAlign.right)
              : Txt.bold(value!, align: TextAlign.right),
        ),
      ],
    ),
  );
}

/// What went wrong, or right, with the last action.
class MsgBox extends StatelessWidget {
  const MsgBox({super.key, this.own, this.dark = false});

  /// A text key of the screen itself, shown before the message of the flow.
  final String? own;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final f = context.f, m = own == null ? f.msg : Msg(own!);
    if (m == null) return const SizedBox.shrink();
    final color = dark ? const Color(0xFFFFDAD4) : (m.good ? const Color(0xFF135C32) : const Color(0xFF8C1D18));
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 4, bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF4A1D17) : (m.good ? C.greenBg : C.redBg),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(m.good ? Icons.check_rounded : Icons.error_outline_rounded, size: 20, color: color),
            const SizedBox(width: 9),
            Expanded(child: Txt(msgText(f.lang, m), size: 14, color: color)),
          ],
        ),
      ),
    );
  }
}

class Field extends StatelessWidget {
  const Field(
    this.label,
    this.controller, {
    super.key,
    this.hint,
    this.icon,
    this.number = false,
    this.max,
    this.formatters = const [],
    this.big = false,
  });
  final String? label, hint;
  final TextEditingController controller;
  final IconData? icon;
  final bool number, big;
  final int? max;
  final List<TextInputFormatter> formatters;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder edge(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: c, width: w),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: Txt.bold(label!, size: 14)),
        TextField(
          controller: controller,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [if (max != null) LengthLimitingTextInputFormatter(max), ...formatters],
          style: TextStyle(fontSize: big ? 21 : 17, fontWeight: big ? FontWeight.w700 : FontWeight.w400, color: C.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Color(0xFF7D6E66)),
            prefixIcon: icon == null ? null : Icon(icon, size: 21, color: const Color(0xFF8A7A71)),
            filled: true,
            fillColor: C.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            enabledBorder: edge(const Color(0xFFE3D2C7), 1),
            focusedBorder: edge(C.vivid, 1.6),
          ),
        ),
      ],
    );
  }
}

/// 1000000 is shown as 1,000,000 while it is typed.
class MoneyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final n = int.tryParse(digits(newValue.text)) ?? 0;
    if (n > 999999999999) return oldValue;
    final s = n == 0 ? '' : money(n);
    return TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
  }
}

class LangSwitch extends StatelessWidget {
  const LangSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f;
    Widget one(String l, String label) => Semantics(
      selected: f.lang == l,
      button: true,
      child: Material(
        color: f.lang == l ? C.orange : Colors.transparent,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          borderRadius: BorderRadius.circular(19),
          onTap: () => context.act.setLang(l),
          child: SizedBox(
            width: 44,
            height: 38,
            child: Center(child: Txt.bold(label, size: 13, color: f.lang == l ? C.white : C.mute)),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: C.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFEBD5C8)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [one('en', 'EN'), one('my', 'MY')]),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(
    this.name, {
    super.key,
    this.icon,
    this.size = 42,
    this.ring = false,
    this.color = C.orange,
    this.back = C.tile,
  });
  final String name;
  final IconData? icon;
  final double size;
  final bool ring;
  final Color color, back;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: back,
      border: ring ? Border.all(color: C.vivid, width: 2.4) : null,
    ),
    child: icon != null || name.isEmpty
        ? Icon(icon ?? Icons.person_outline_rounded, size: size * .5, color: color)
        : Txt.bold(name.characters.first.toUpperCase(), size: size * .36, color: color),
  );
}

/// Counts down to [until] by the clock of the flow, and rebuilds once when it is over.
class Countdown extends StatefulWidget {
  const Countdown(this.until, this.show, {super.key, this.over});
  final DateTime until;
  final Widget Function(Duration left) show;
  final Widget? over;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.until.difference(context.f.now());
    return left <= Duration.zero ? (widget.over ?? const SizedBox.shrink()) : widget.show(left);
  }
}

class LockLine extends StatelessWidget {
  const LockLine(this.until, {super.key, this.dark = false});
  final DateTime? until;
  final bool dark;

  @override
  Widget build(BuildContext context) => until == null
      ? const SizedBox.shrink()
      : Countdown(
          until!,
          (d) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Txt.bold(
              context.t('wait_left', {'t': clock(d)}),
              align: TextAlign.center,
              color: dark ? const Color(0xFFFFB08A) : C.red,
            ),
          ),
        );
}

// PIN -------------------------------------------------------------------------------------

/// Six digits from our own keys: the PIN never passes through the keyboard of the phone.
mixin PinState<T extends StatefulWidget> on State<T> {
  String pin = '';
  bool _sending = false;

  /// Called with six digits. They are cleared when it is done.
  Future<void> filled(String pin);

  Future<void> press(String key) async {
    if (_sending || context.act.busy) return;
    if (key == 'x') {
      if (pin.isNotEmpty) setState(() => pin = pin.substring(0, pin.length - 1));
      return;
    }
    if (pin.length >= 6) return;
    unawaited(HapticFeedback.selectionClick());
    setState(() => pin += key);
    if (pin.length < 6) return;
    _sending = true;
    try {
      await filled(pin);
    } finally {
      _sending = false;
      if (mounted) setState(() => pin = '');
    }
  }

  /// [field] is the row inside a text box.
  Widget dots({bool field = false}) => Semantics(
    label: '${pin.length}/6',
    child: Padding(
      padding: field ? EdgeInsets.zero : const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        mainAxisAlignment: field ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 6; i++)
            Container(
              width: field ? 13 : 15,
              height: field ? 13 : 15,
              margin: field ? const EdgeInsets.only(right: 13) : const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < pin.length ? C.vivid : Colors.transparent,
                border: Border.all(color: i < pin.length ? C.vivid : const Color(0xFFD9AE95), width: 2),
              ),
            ),
        ],
      ),
    ),
  );

  Widget keys() {
    // Only one set of keys at a time: ours comes back when the phone's keyboard closes.
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return Btn(context.t('continue'), () => FocusManager.instance.primaryFocus?.unfocus());
    }
    Widget key(String k) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      child: Material(
        color: C.white,
        shape: const StadiumBorder(side: BorderSide(color: C.line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => press(k),
          child: SizedBox(
            height: 56,
            child: Center(child: Txt(k, size: 25, w: FontWeight.w500)),
          ),
        ),
      ),
    );
    Widget row(List<Widget> c) => Row(children: [for (final x in c) Expanded(child: x)]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
          ])
            row([for (final k in r) key(k)]),
          row([
            const SizedBox(),
            key('0'),
            IconButton(
              onPressed: () => press('x'),
              tooltip: context.t('back'),
              iconSize: 26,
              color: C.ink,
              icon: const Icon(Icons.backspace_outlined),
            ),
          ]),
        ],
      ),
    );
  }
}

// Orange card, charts ------------------------------------------------------------------------

class OrangeCard extends StatelessWidget {
  const OrangeCard({super.key, required this.child, this.radius = 20, this.height});
  final Widget child;
  final double radius;
  final double? height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: C.card),
      child: CustomPaint(
        painter: const WavesPainter(),
        child: SizedBox(
          width: double.infinity,
          height: height,
          // Material sets a text style of its own, so the white goes inside.
          child: Material(
            type: MaterialType.transparency,
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: C.white),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

class WavesPainter extends CustomPainter {
  const WavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 350, size.height / 190);
    for (var i = 0; i < 7; i++) {
      canvas.drawPath(
        Path()
          ..moveTo(120.0 + i * 17, 200)
          ..cubicTo(170.0 + i * 13, 120.0 - i * 5, 215.0 + i * 9, 165.0 - i * 13, 360, 26.0 + i * 15),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Color.fromRGBO(255, 255, 255, .2 - i * .018),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(WavesPainter oldDelegate) => false;
}

/// Money out for each of the last seven days.
class WeekLine extends StatelessWidget {
  const WeekLine(this.days, {super.key});
  final List<int> days;

  @override
  Widget build(BuildContext context) => Semantics(
    label: days.map(money).join(', '),
    child: CustomPaint(size: const Size(132, 58), painter: _WeekPainter(days)),
  );
}

class _WeekPainter extends CustomPainter {
  _WeekPainter(this.days);
  final List<int> days;

  @override
  void paint(Canvas canvas, Size size) {
    final top = math.max(1, days.fold(0, math.max));
    final p = [
      for (final (i, n) in days.indexed)
        Offset(4 + i * (size.width - 8) / 6, size.height - 7 - n / top * (size.height - 16)),
    ];
    final line = Path()..moveTo(p.first.dx, p.first.dy);
    for (final o in p.skip(1)) {
      line.lineTo(o.dx, o.dy);
    }
    final area = Path.from(line)
      ..lineTo(p.last.dx, size.height - 2)
      ..lineTo(p.first.dx, size.height - 2)
      ..close();
    canvas
      ..drawPath(area, Paint()..color = const Color(0x1FF25C05))
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = C.vivid,
      )
      ..drawCircle(p.last, 5, Paint()..color = C.white)
      ..drawCircle(p.last, 3.6, Paint()..color = C.vivid);
  }

  @override
  bool shouldRepaint(_WeekPainter oldDelegate) => oldDelegate.days.join() != days.join();
}

/// Money out against money in.
class Donut extends StatelessWidget {
  const Donut(this.moneyOut, this.moneyIn, {super.key});
  final int moneyOut, moneyIn;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size.square(140), painter: _DonutPainter(moneyOut, moneyIn));
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.moneyOut, this.moneyIn);
  final int moneyOut, moneyIn;

  @override
  void paint(Canvas canvas, Size size) {
    const thick = 28.0;
    final box = (Offset.zero & size).deflate(thick / 2), all = moneyOut + moneyIn;
    Paint pen(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thick
      ..color = c;
    if (all == 0) {
      canvas.drawArc(box, 0, math.pi * 2, false, pen(const Color(0xFFF3E5DB)));
      return;
    }
    final part = moneyOut / all * math.pi * 2, gap = moneyOut > 0 && moneyIn > 0 ? .05 : 0.0;
    if (moneyIn > 0)
      canvas.drawArc(box, -math.pi / 2 + part, math.max(.01, math.pi * 2 - part - gap), false, pen(C.soft));
    if (moneyOut > 0) canvas.drawArc(box, -math.pi / 2, math.max(.01, part - gap), false, pen(C.vivid));
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) => oldDelegate.moneyOut != moneyOut || oldDelegate.moneyIn != moneyIn;
}

// Shared rows -----------------------------------------------------------------------------------

class TxnRow extends StatelessWidget {
  const TxnRow(this.txn, {super.key, this.time = false});
  final Txn txn;
  final bool time;

  @override
  Widget build(BuildContext context) {
    final at = whenText(txn.at), under = [if (time) at.substring(11), if (txn.note.isNotEmpty) txn.note];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Avatar(txn.counterparty),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.bold(txn.counterparty, lines: 1),
                Txt(under.isEmpty ? at : under.join(' · '), size: 13, color: C.mute, lines: 1),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Txt('${txn.isIn ? '+' : '−'}${money(txn.amount)}', w: FontWeight.w700, color: txn.isIn ? C.green : C.ink),
        ],
      ),
    );
  }
}

class Steps extends StatelessWidget {
  const Steps(this.n, {super.key});
  final int n;

  @override
  Widget build(BuildContext context) {
    final until = context.f.kycUntil;
    return Column(
      children: [
        Row(
          children: [
            for (var i = 1; i <= 4; i++)
              Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: i < 4 ? 6 : 0),
                  decoration: BoxDecoration(
                    color: i <= n ? C.vivid : const Color(0xFFF3DDD0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: Txt.mute(context.t('step', {'n': n}), size: 13)),
            if (until != null) Countdown(until, (d) => Txt.mute(clock(d), size: 13)),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// A large round mark above a message.
/// A face in the corners of a viewfinder, the sign that phones and banking apps use for a face scan. The Material icons
/// have none. Drawn for this app, see `assets/BankIcons.ttf`.
const faceScan = IconData(0xe900, fontFamily: 'BankIcons');

class Mark extends StatelessWidget {
  const Mark(this.icon, {super.key, this.color = C.vivid, this.back = C.tile, this.top = 60});
  final IconData icon;
  final Color color, back;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 18),
    child: Center(
      child: Container(
        width: 92,
        height: 92,
        decoration: BoxDecoration(color: back, shape: BoxShape.circle),
        child: Icon(icon, size: 48, color: color),
      ),
    ),
  );
}

class Tips extends StatelessWidget {
  const Tips({super.key});

  @override
  Widget build(BuildContext context) => Rows([
    for (final (icon, key) in const [
      (Icons.badge_outlined, 'consent_1'),
      (Icons.wb_sunny_outlined, 'consent_2'),
      (Icons.schedule_rounded, 'consent_3'),
    ])
      Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: C.tile, borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, size: 22, color: C.vivid),
            ),
            const SizedBox(width: 14),
            Expanded(child: Txt.bold(context.t(key))),
          ],
        ),
      ),
  ]);
}

const gap8 = SizedBox(height: 8), gap14 = SizedBox(height: 14), gap22 = SizedBox(height: 22);

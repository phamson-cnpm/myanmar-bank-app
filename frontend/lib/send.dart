import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'parts.dart';

const _pale = Color(0xFFFFF1E8), _hint = Color(0xFF7D6E66), _brown = Color(0xFF5B2A08);

/// Who gets the money: a saved person, a pasted message, a code, a number or a template.
class SendScreen extends StatefulWidget {
  const SendScreen({super.key});

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  final _find = TextEditingController();

  /// The number of the person who is chosen.
  String? _chosen;
  bool _nothing = false;

  @override
  void dispose() {
    _find.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final s = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
    if (!mounted) return;
    setState(() {
      _nothing = s.isEmpty;
      if (s.isNotEmpty) _find.text = s.length > 500 ? s.substring(0, 500) : s;
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = context.f, q = _find.text, hit = readMessage(q);
    final show = hit == null ? f.findPeople(q) : f.people;
    final to = show.where((p) => p.number == _chosen).firstOrNull;
    return Frame(
      title: context.t('send_t'),
      sheet: true,
      scroll: false,
      under: const Align(alignment: Alignment.topCenter, child: _OrangeTop()),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt(context.t('balance'), size: 14, w: FontWeight.w500, color: C.white),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Txt(money(f.account?.balance ?? 0), size: 30, w: FontWeight.w800, color: C.white),
                      const SizedBox(width: 7),
                      Txt(context.t('mmk'), size: 16, w: FontWeight.w600, color: C.white),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _search(context, hit != null),
                  gap14,
                  if (_nothing) const MsgBox(own: 'paste_none') else const MsgBox(),
                  if (hit != null) ...[_found(context, f, hit.number, hit.amount), gap14],
                  _ways(context, f),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Txt(context.t('choose_t'), size: 17, w: FontWeight.w700)),
                      Btn(context.t('add_new'), () => context.act.tab(Screen.people), plain: true),
                    ],
                  ),
                  _list(context, f, show),
                ],
              ),
            ),
          ),
        ],
      ),
      foot: Btn(
        to == null ? context.t('new_transfer') : context.t('send_to', {'name': to.label}),
        () => context.act.openForm(to: to?.number ?? ''),
        icon: Icons.arrow_upward_rounded,
      ),
    );
  }

  Widget _search(BuildContext context, bool hit) {
    OutlineInputBorder edge(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: c, width: 1.5),
    );
    Widget link(IconData icon, String key, VoidCallback onTap) => InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 21, color: C.vivid),
            const SizedBox(width: 7),
            Txt.bold(context.t(key), size: 14, color: _brown),
          ],
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: C.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x24783C18), blurRadius: 26, offset: Offset(0, 12))],
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            TextField(
              controller: _find,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() => _nothing = false),
              style: const TextStyle(fontSize: 16, color: C.ink),
              decoration: InputDecoration(
                hintText: context.t('find_ph'),
                hintStyle: const TextStyle(fontSize: 16, color: _hint),
                prefixIcon: const Icon(Icons.search_rounded, size: 23, color: C.orange),
                suffixIcon: _find.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () => setState(_find.clear),
                        tooltip: context.t('clear'),
                        icon: const Icon(Icons.close_rounded, size: 20, color: C.mute),
                      ),
                filled: true,
                fillColor: _pale,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                enabledBorder: edge(hit ? C.vivid : const Color(0xFFFFD9C2)),
                focusedBorder: edge(C.vivid),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceAround,
                spacing: 8,
                children: [
                  link(Icons.content_paste_rounded, 'paste', _paste),
                  link(Icons.qr_code_scanner_rounded, 'scan_qr', () => context.act.openQr(mine: false)),
                  link(Icons.qr_code_2_rounded, 'my_qr', () => context.act.openQr(mine: true)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The number and the amount in a pasted message.
  Widget _found(BuildContext context, AppFlow f, String number, int amount) {
    final who = f.people.where((p) => p.number == number).firstOrNull;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _pale,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF2A06C), width: 1.5),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => context.act.openForm(to: number, amount: amount),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Avatar(who?.label ?? '', size: 44, color: C.white, back: C.orange),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.bold(context.t('paste_hit'), size: 13, color: const Color(0xFF8F3400)),
                      Txt.bold(who?.label ?? context.t('new_account'), size: 16, lines: 1),
                      Txt.mute([number, if (amount > 0) '${money(amount)} ${context.t('mmk')}'].join(' · '), size: 14),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: C.orange),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _ways(BuildContext context, AppFlow f) {
    final act = context.act;
    Widget way(IconData icon, String key, VoidCallback onTap) => Expanded(
      child: Semantics(
        button: true,
        child: InkResponse(
          onTap: onTap,
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: C.white,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Color(0x24783C18), blurRadius: 16, offset: Offset(0, 6))],
                ),
                child: Icon(icon, size: 27, color: const Color(0xFFE4570A)),
              ),
              gap8,
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Txt.bold(context.t(key), size: 13, align: TextAlign.center, lines: 2),
              ),
            ],
          ),
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        way(Icons.account_balance_outlined, 'by_account', act.openForm),
        // These two need a call that finds the account behind a phone or a card.
        if (f.finder != null) ...[
          way(Icons.phone_iphone_rounded, 'by_phone', () => act.openForm(by: SendBy.phone)),
          way(Icons.credit_card_rounded, 'by_card', () => act.openForm(by: SendBy.card)),
        ],
        way(Icons.bookmark_border_rounded, 'templates', () => act.open(Screen.templates)),
      ],
    );
  }

  Widget _list(BuildContext context, AppFlow f, List<Person> show) => Box(
    round: 20,
    child: show.isEmpty
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
            child: Txt.mute(context.t(f.people.isEmpty ? 'no_people' : 'nobody'), align: TextAlign.center),
          )
        : Column(
            children: [
              for (final (i, p) in show.indexed) ...[
                if (i > 0) const Divider(height: 1, thickness: 1, color: C.line),
                _person(context, f, p),
              ],
            ],
          ),
  );

  Widget _person(BuildContext context, AppFlow f, Person p) {
    final on = p.number == _chosen, t = f.lastWith(p);
    return ColoredBox(
      color: on ? _pale : C.white,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              selected: on,
              button: true,
              child: InkWell(
                onTap: () => setState(() => _chosen = on ? null : p.number),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 9, 4, 9),
                  child: Row(
                    children: [
                      on
                          ? const Avatar('', icon: Icons.check_rounded, size: 44, color: C.white, back: C.orange)
                          : Avatar(p.label, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Txt.bold(p.label, size: 16, lines: 1),
                            Txt(
                              t == null
                                  ? p.number
                                  : '${context.t(t.isIn ? 'got_n' : 'sent_n', {'n': money(t.amount)})} · ${_day(context, t.at)}',
                              size: 14,
                              color: C.mute,
                              lines: 1,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: () => context.act.openChat(p),
            tooltip: context.t('chat_with', {'name': p.label}),
            icon: Avatar('', icon: Icons.chat_bubble_outline_rounded, size: 40, back: on ? C.white : C.tile),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

String _day(BuildContext context, DateTime t) => dayText(context.act.lang, t, context.act.now()) ?? context.t('today');

class _OrangeTop extends StatelessWidget {
  const _OrangeTop();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
    child: OrangeCard(radius: 0, height: MediaQuery.paddingOf(context).top + 206, child: const SizedBox()),
  );
}

/// Bank, number, name, amount and note. The name comes by itself once the number is whole.
class TransferScreen extends StatefulWidget {
  const TransferScreen({super.key});

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  late final _number = TextEditingController(text: _pretty(context.act.typed));
  late final _amount = TextEditingController(text: context.act.amount == 0 ? '' : money(context.act.amount));
  late final _note = TextEditingController(text: context.act.note);
  late final SendBy _by = context.act.by;

  int get _n => int.tryParse(digits(_amount.text)) ?? 0;

  String _pretty(String d) => switch (_by) {
    SendBy.account => d,
    SendBy.phone => prettyTyped(d),
    SendBy.card => prettyCard(d),
  };

  @override
  void initState() {
    super.initState();
    // Made now: a box that was never shown must not be made while the screen closes.
    _number;
    _amount.addListener(_redraw);
    _note;
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _number.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _go() {
    FocusScope.of(context).unfocus();
    context.act.sendForm(_n, _note.text);
  }

  @override
  Widget build(BuildContext context) {
    final f = context.f, a = f.account, over = _n > (a?.balance ?? 0);
    final bad = const [Look.missing, Look.own, Look.failed].contains(f.look);
    final rule = bad
        ? 'rule_check'
        : !f.toReady
        ? 'rule_${_by.name}'
        : _n == 0
        ? 'rule_amount'
        : over
        ? 'rule_over'
        : _n >= (f.me?.faceFrom ?? 0)
        ? 'rule_face'
        : 'rule_pin';
    return Frame(
      title: context.t('form_${_by.name}'),
      sheet: true,
      body: Column(
        children: [
          const MsgBox(),
          if (a != null)
            Box(
              round: 20,
              pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Txt.mute(context.t('from_l'), size: 13), Txt.bold(a.number, size: 16)],
                    ),
                  ),
                  Txt('${money(a.balance)} ${context.t('mmk')}', size: 16, w: FontWeight.w700),
                ],
              ),
            ),
          const SizedBox(height: 10),
          _to(context, f),
          const SizedBox(height: 10),
          _howMuch(context, a, over),
          const SizedBox(height: 10),
          Box(
            round: 20,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Txt.mute(context.t('note_l')),
                      const SizedBox(width: 12),
                      Expanded(child: _Bare(_note, hint: context.t('note_s'), max: 140)),
                    ],
                  ),
                ),
                if (f.toReady) ...[
                  const Divider(height: 1, thickness: 1, color: C.line),
                  _switch(context, 'as_template', f.asTemplate, context.act.setTemplate),
                ],
                if (f.canSave) ...[
                  const Divider(height: 1, thickness: 1, color: C.line),
                  _switch(context, 'save_person', f.save, context.act.setSave),
                ],
              ],
            ),
          ),
        ],
      ),
      foot: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.verified_user_outlined, size: 18, color: C.orange),
              const SizedBox(width: 8),
              Flexible(child: Txt.mute(context.t(rule), size: 14, align: TextAlign.center)),
            ],
          ),
          const SizedBox(height: 10),
          Btn(context.t('continue'), _go, on: f.toReady && _n > 0 && !over),
        ],
      ),
    );
  }

  static Widget _switch(BuildContext context, String key, bool on, void Function(bool) set) => SwitchListTile(
    value: on,
    onChanged: set,
    activeTrackColor: C.orange,
    dense: true,
    contentPadding: const EdgeInsets.only(left: 16, right: 10),
    title: Txt(context.t(key), size: 16),
  );

  Widget _to(BuildContext context, AppFlow f) {
    final many = f.banks.length > 1;
    return Box(
      round: 20,
      child: Column(
        children: [
          if (_by == SendBy.account) ...[
            InkWell(
              onTap: many ? () => _askBank(context) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Row(
                  children: [
                    Avatar(f.bank, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Txt.mute(context.t('bank_l'), size: 13), Txt.bold(f.bank, size: 16)],
                      ),
                    ),
                    if (many) const Icon(Icons.expand_more_rounded, color: Color(0xFF7A675C)),
                  ],
                ),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: C.line),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 9, 6, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.mute(context.t('by_${_by.name}'), size: 13),
                      _Bare(
                        _number,
                        number: true,
                        size: 19,
                        weight: FontWeight.w600,
                        hint: switch (_by) {
                          SendBy.account => context.t('num_ph'),
                          SendBy.phone => '09 770 000 001',
                          SendBy.card => context.t('card_ph'),
                        },
                        formatters: [NumberFormatter(_pretty, f.maxDigits)],
                        onChanged: context.act.typeNumber,
                      ),
                    ],
                  ),
                ),
                if (f.typed.isNotEmpty)
                  IconButton(
                    onPressed: () {
                      _number.clear();
                      context.act.typeNumber('');
                    },
                    tooltip: context.t('clear'),
                    icon: const Icon(Icons.close_rounded, size: 20, color: C.mute),
                  ),
              ],
            ),
          ),
          _look(context, f),
        ],
      ),
    );
  }

  /// Whose number it is, or why there is no name.
  Widget _look(BuildContext context, AppFlow f) {
    const grey = (C.white, C.mute), warm = (_pale, Color(0xFF8F3400)), red = (C.redBg, Color(0xFF8C1D18));
    final ((back, ink), icon, key) = switch (f.look) {
      Look.idle => (grey, Icons.info_outline_rounded, f.finder == null ? 'look_later_idle' : 'look_idle'),
      Look.busy => (warm, null, 'look_busy'),
      Look.found => ((C.greenBg, const Color(0xFF135C32)), Icons.check_rounded, 'holder_l'),
      Look.later => (grey, Icons.info_outline_rounded, 'look_later'),
      Look.missing => (red, Icons.error_outline_rounded, 'look_no_${_by.name}'),
      Look.own => (red, Icons.error_outline_rounded, 'look_own'),
      Look.failed => (red, Icons.refresh_rounded, 'look_failed'),
    };
    final named = f.look == Look.found;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: back,
        child: InkWell(
          onTap: f.look == Look.failed ? context.act.lookAgain : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: C.line)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            child: Row(
              children: [
                if (icon == null)
                  SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: ink))
                else
                  Icon(icon, size: 23, color: ink),
                const SizedBox(width: 13),
                Expanded(
                  child: named
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Txt(context.t(key), size: 13, color: ink),
                            Txt(f.foundName, size: 17, w: FontWeight.w700, color: ink),
                          ],
                        )
                      : Txt(context.t(key), color: ink, w: back == C.white ? FontWeight.w400 : FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _howMuch(BuildContext context, Account? a, bool over) => Box(
    round: 20,
    pad: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.mute(context.t('amount_l'), size: 13),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: _Bare(
                _amount,
                number: true,
                size: 35,
                weight: FontWeight.w800,
                hint: '0',
                color: over ? C.red : C.ink,
                formatters: [MoneyFormatter()],
              ),
            ),
            const SizedBox(width: 10),
            Txt(context.t('mmk'), w: FontWeight.w700, color: C.mute),
          ],
        ),
        Txt(
          over
              ? context.t('you_have', {'n': money(a?.balance ?? 0)})
              : (_n == 0 ? context.t('words_ph') : amountWords(context.act.lang, _n)),
          size: 14,
          color: over ? C.red : C.mute,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (i, n) in const [20000, 50000, 100000, 500000].indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Material(
                  color: C.bg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFFEBD5C8)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _amount.text = money(n),
                    child: SizedBox(
                      height: 44,
                      child: Center(child: Txt.bold('${n ~/ 1000}K', size: 14, color: _brown)),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );

  static Future<void> _askBank(BuildContext context) async {
    final act = context.act;
    final to = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: C.white,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.bold(text(act.lang, 'bank_t'), size: 20),
              gap8,
              for (final b in act.banks)
                Semantics(
                  selected: b == act.bank,
                  button: true,
                  child: InkWell(
                    onTap: () => Navigator.of(sheet).pop(b),
                    child: SizedBox(
                      height: 56,
                      child: Row(
                        children: [
                          Avatar(b, size: 38),
                          const SizedBox(width: 12),
                          Expanded(child: Txt(b, size: 17, w: FontWeight.w500)),
                          if (b == act.bank) const Icon(Icons.check_rounded, color: C.orange),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (to != null) act.pickBank(to);
  }
}

/// A text box without a frame of its own, for use inside a card.
class _Bare extends StatelessWidget {
  const _Bare(
    this.controller, {
    required this.hint,
    this.number = false,
    this.size = 16,
    this.weight = FontWeight.w400,
    this.color = C.ink,
    this.max,
    this.formatters = const [],
    this.onChanged,
  });
  final TextEditingController controller;
  final String hint;
  final bool number;
  final double size;
  final FontWeight weight;
  final Color color;
  final int? max;
  final List<TextInputFormatter> formatters;
  final void Function(String)? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    autocorrect: false,
    enableSuggestions: false,
    inputFormatters: [if (max != null) LengthLimitingTextInputFormatter(max), ...formatters],
    style: TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
    decoration: InputDecoration(
      hintText: hint,
      // A long hint must not be as large as the figures.
      hintStyle: TextStyle(
        fontSize: hint == '0' ? size : 16,
        fontWeight: hint == '0' ? weight : FontWeight.w400,
        color: _hint,
      ),
      border: InputBorder.none,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(vertical: size > 30 ? 2 : (size > 17 ? 5 : 13)),
    ),
  );
}

/// Digits with spaces in between, as [show] sets them. The cursor stays after the same digit.
class NumberFormatter extends TextInputFormatter {
  NumberFormatter(this.show, this.max);
  final String Function(String digits) show;
  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text, all = digits(raw), s = show(all.length > max ? all.substring(0, max) : all);
    final end = newValue.selection.end, left = digits(raw.substring(0, end < 0 ? raw.length : end)).length;
    var at = 0;
    for (var n = 0; at < s.length && n < left; at++) {
      if (s[at] != ' ') n++;
    }
    return TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: at),
    );
  }
}

/// The transfers with one saved person, and the next one.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _amount = TextEditingController(), _note = TextEditingController();

  /// Kept, because the flow may have forgotten it while this screen slides away.
  Person? _last;

  int get _n => int.tryParse(digits(_amount.text)) ?? 0;

  @override
  void initState() {
    super.initState();
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = context.f, p = _last = f.chatWith ?? _last;
    if (p == null) return const Frame(body: SizedBox());
    final have = f.account?.balance ?? 0, over = _n > have;
    return Frame(
      sheet: true,
      scroll: false,
      head: _head(context, f, p),
      body: f.chat.isEmpty
          ? Center(child: f.busy ? null : Txt.mute(context.t('chat_none')))
          : ListView(
              reverse: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                for (final (i, t) in f.chat.indexed) ...[
                  _bubble(context, t),
                  // From the newest up: the day stands above its first transfer.
                  if (i + 1 == f.chat.length || isoDay(f.chat[i + 1].at) != isoDay(t.at))
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 10),
                      child: Txt(
                        _day(context, t.at),
                        size: 13,
                        w: FontWeight.w600,
                        color: C.mute,
                        align: TextAlign.center,
                      ),
                    ),
                ],
                if (f.chatMixed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Txt.mute(context.t('chat_mixed'), size: 13.5, align: TextAlign.center),
                  ),
              ],
            ),
      foot: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MsgBox(),
          Row(
            children: [
              Expanded(
                child: Txt(
                  over ? context.t('short_over') : context.t('you_have', {'n': money(have)}),
                  size: 14,
                  color: over ? C.red : C.ink,
                ),
              ),
              if (_n > 0 && !over)
                Txt.bold(
                  context.t(_n >= (f.me?.faceFrom ?? 0) ? 'short_face' : 'short_pin'),
                  size: 14,
                  color: const Color(0xFFB94200),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _boxes(context)),
              const SizedBox(width: 10),
              _send(context, f, p, over),
            ],
          ),
        ],
      ),
    );
  }

  Widget _head(BuildContext context, AppFlow f, Person p) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: C.line)),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 6, 10),
      child: Row(
        children: [
          IconButton(
            onPressed: f.canGoBack ? context.act.back : null,
            tooltip: context.t('back'),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 21, color: C.ink),
          ),
          Avatar(p.label, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.bold(p.label, size: 16, lines: 1),
                Txt('${f.banks.first} · ${p.number}', size: 13, color: C.mute, lines: 1),
              ],
            ),
          ),
          IconButton(
            onPressed: () => context.act.openForm(to: p.number, amount: _n, note: _note.text),
            tooltip: context.t('full_form'),
            icon: const Icon(Icons.article_outlined, color: C.orange),
          ),
        ],
      ),
    ),
  );

  static Widget _bubble(BuildContext context, Txn t) {
    final ink = t.isIn ? C.ink : C.white;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: t.isIn ? Alignment.centerLeft : Alignment.centerRight,
        child: FractionallySizedBox(
          widthFactor: .82,
          child: Align(
            alignment: t.isIn ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: t.isIn ? C.white : C.orange,
                border: Border.all(color: t.isIn ? C.line : C.orange),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(t.isIn ? 6 : 20),
                  bottomRight: Radius.circular(t.isIn ? 20 : 6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt(
                    '${t.isIn ? '+' : ''}${money(t.amount)} ${context.t('mmk')}',
                    size: 19,
                    w: FontWeight.w700,
                    color: ink,
                  ),
                  if (t.note.isNotEmpty) Txt(t.note, size: 14, color: ink),
                  Txt(whenText(t.at).substring(11), size: 13, color: ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _boxes(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
    decoration: BoxDecoration(
      color: _pale,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFFFD9C2), width: 1.5),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _Bare(
                  _amount,
                  number: true,
                  size: 24,
                  weight: FontWeight.w700,
                  hint: '0',
                  formatters: [MoneyFormatter()],
                ),
              ),
              Txt(context.t('mmk'), size: 13, w: FontWeight.w700, color: C.mute),
            ],
          ),
          _Bare(_note, hint: context.t('note_s'), size: 17.5, max: 140),
        ],
      ),
    ),
  );

  Widget _send(BuildContext context, AppFlow f, Person p, bool over) => IconButton(
    onPressed: _n == 0 || over || f.busy
        ? null
        : () {
            FocusScope.of(context).unfocus();
            context.act.createTransfer(p.number, _n, _note.text);
          },
    tooltip: context.t('send_now'),
    style: IconButton.styleFrom(
      minimumSize: const Size(58, 58),
      backgroundColor: C.orange,
      foregroundColor: C.white,
      disabledBackgroundColor: const Color(0xFFEBDDD4),
      disabledForegroundColor: const Color(0xFF75665E),
    ),
    icon: const Icon(Icons.arrow_upward_rounded, size: 27),
  );
}

/// Transfers to do again, kept on this phone.
class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f;
    return Frame(
      title: context.t('templates'),
      sheet: true,
      body: f.templates.isEmpty
          ? Box(
              pad: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              child: Column(
                children: [
                  const Icon(Icons.bookmark_border_rounded, size: 34, color: C.mute),
                  const SizedBox(height: 10),
                  Txt.mute(context.t('tpl_none'), align: TextAlign.center),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.mute(context.t('tpl_b')),
                gap14,
                for (final t in f.templates) ...[_one(context, t), const SizedBox(height: 12)],
              ],
            ),
      foot: Btn(context.t('tpl_new'), () => context.act.openForm(template: true)),
    );
  }

  static Widget _one(BuildContext context, Template t) => Box(
    round: 20,
    child: InkWell(
      onTap: () => context.act.useTemplate(t),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 6, 13),
        child: Row(
          children: [
            const Avatar('', icon: Icons.bookmark_border_rounded, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt(t.name, size: 16, w: FontWeight.w700, lines: 1),
                  Txt('${t.holder} · ${t.number}', size: 14, color: C.mute, lines: 1),
                  Txt('${money(t.amount)} ${context.t('mmk')}', size: 16, w: FontWeight.w700, color: C.orange),
                ],
              ),
            ),
            IconButton(
              onPressed: () => context.act.removeTemplate(t),
              tooltip: '${context.t('remove')} ${t.name}',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFF7A675C)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The last look before the PIN: a sheet over the form or the chat.
class ConfirmSheet extends StatefulWidget {
  const ConfirmSheet({super.key});

  @override
  State<ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<ConfirmSheet> {
  /// Kept, because the order is gone from the flow while this sheet slides away.
  Transfer? _last;

  @override
  Widget build(BuildContext context) {
    final f = context.f, t = _last = f.transfer ?? _last, a = f.account;
    if (t == null) return const SizedBox();
    Widget row(String key, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.mute(context.t(key)),
          const SizedBox(width: 16),
          Expanded(child: Txt.bold(value, align: TextAlign.right)),
        ],
      ),
    );
    final mmk = context.t('mmk');
    final rows = [
      row('to_who', t.toName),
      if (f.by == SendBy.phone) row('by_phone', prettyTyped(f.typed)),
      if (f.by == SendBy.card) row('by_card', prettyCard(f.typed)),
      row('account_s', '${f.bank} · ${t.to}'),
      if (t.note.isNotEmpty) row('note_l', t.note),
      if (a != null) row('after', '${money(a.balance - t.amount)} $mmk'),
    ];
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: context.act.back,
              child: const SizedBox.expand(),
            ),
          ),
          Container(
            width: double.infinity,
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
            decoration: const BoxDecoration(
              color: C.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Txt.mute(context.t('confirm_t'), align: TextAlign.center),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Txt('${money(t.amount)} $mmk', size: 34, w: FontWeight.w800, color: C.orange),
                    ),
                    const SizedBox(height: 10),
                    const MsgBox(),
                    for (final r in rows) ...[const Divider(height: 1, thickness: 1, color: C.line), r],
                    gap8,
                    if (f.unsure)
                      Btn(context.t('check_now'), context.act.checkTransfer)
                    else ...[
                      Countdown(t.expiresAt, (d) => Txt.mute(context.t('within', {'t': clock(d)}), size: 14)),
                      gap8,
                      Btn(context.t(t.needsFace ? 'go_face' : 'go_pin'), context.act.askPin),
                      Btn(context.t('go_back'), context.act.back, plain: true),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

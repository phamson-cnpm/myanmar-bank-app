import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';

import 'notices.dart' show BellButton;
import 'parts.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _hidden = false;

  @override
  Widget build(BuildContext context) {
    final f = context.f, me = f.me;
    if (me == null) return const Frame(head: SizedBox(), body: SizedBox());
    return Frame(
      tabs: true,
      onRefresh: context.act.refresh,
      head: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
        child: Row(
          children: [
            Avatar(me.fullName ?? '', size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Brand(),
                  Txt(
                    me.fullName == null ? prettyPhone(me.phone) : context.t('hello', {'name': me.fullName!}),
                    size: 14,
                    lines: 1,
                  ),
                  const VerifiedPill(),
                ],
              ),
            ),
            const BellButton(),
          ],
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MsgBox(),
          if (f.account != null) _balance(context, f, me),
          gap14,
          _tiles(context),
          gap14,
          _week(context, f),
          gap22,
          Row(
            children: [
              Expanded(child: Txt.bold(context.t('recent_t'), size: 16)),
              Btn(context.t('see_all'), () => context.act.tab(Screen.statement), plain: true),
            ],
          ),
          if (f.recent.isEmpty)
            const Empty(Icons.receipt_long_outlined)
          else
            Rows([for (final t in f.recent.take(5)) TxnRow(t)]),
        ],
      ),
    );
  }

  Widget _balance(BuildContext context, AppFlow f, Me me) => OrangeCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt(context.t('balance'), size: 13, w: FontWeight.w500),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Txt(_hidden ? '••••••' : money(f.account!.balance), size: 31, w: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Txt(context.t('mmk'), w: FontWeight.w600),
                ],
              ),
              gap8,
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip(Txt.bold(f.account!.number, size: 13, color: const Color(0xFFB94200)), full: true),
                  _chip(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          size: 17,
                          color: C.white,
                        ),
                        const SizedBox(width: 6),
                        Txt.bold(context.t(_hidden ? 'show' : 'hide'), size: 13, color: C.white),
                      ],
                    ),
                    onTap: () => setState(() => _hidden = !_hidden),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Darker behind the small figures, so that they stay readable where the card is light.
        ColoredBox(
          color: const Color(0x4D782600),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _figure(context.t('daily'), money(me.dailyLimit)),
                const VerticalDivider(width: 1, color: Color(0x57FFFFFF)),
                _figure(context.t('face_from'), money(me.faceFrom)),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  static Widget _figure(String name, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 9, 8, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt(name, size: 13),
          Txt(value, size: 14, w: FontWeight.w700),
        ],
      ),
    ),
  );

  static Widget _chip(Widget child, {bool full = false, VoidCallback? onTap}) => Material(
    color: full ? C.white : Colors.transparent,
    shape: StadiumBorder(side: BorderSide(color: full ? C.white : const Color(0xA6FFFFFF))),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), child: child),
    ),
  );

  Widget _tiles(BuildContext context) {
    final act = context.act;
    Widget tile(IconData icon, String key, VoidCallback onTap, {bool hot = false}) => Expanded(
      child: Container(
        height: 98,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: C.tile,
          gradient: hot ? C.card : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 28, color: hot ? C.white : C.vivid),
                  const SizedBox(height: 5),
                  Txt(
                    context.t(key),
                    size: 13,
                    w: FontWeight.w600,
                    color: hot ? C.white : const Color(0xFF3B2A22),
                    align: TextAlign.center,
                    lines: 2,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    const between = SizedBox(width: 10);
    return Column(
      children: [
        Row(
          children: [
            tile(Icons.swap_horiz_rounded, 'q_transfer', act.openTransfer, hot: true),
            between,
            tile(Icons.people_outline_rounded, 'q_people', () => act.tab(Screen.people)),
            between,
            tile(Icons.format_list_bulleted_rounded, 'q_statement', () => act.tab(Screen.statement)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            tile(Icons.qr_code_2_rounded, 'my_qr', () => act.openQr(mine: true)),
            between,
            tile(Icons.key_rounded, 'q_pin', () => act.open(Screen.changePin)),
            between,
            tile(Icons.badge_outlined, 'q_profile', () => act.open(Screen.details)),
          ],
        ),
      ],
    );
  }

  Widget _week(BuildContext context, AppFlow f) => Box(
    pad: const EdgeInsets.all(16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.bold(context.t('week_t')),
              gap8,
              Txt.mute(context.t('spent'), size: 13),
              Txt('${money(f.weekOut)} ${context.t('mmk')}', size: 19, w: FontWeight.w700),
            ],
          ),
        ),
        WeekLine(f.weekDays),
      ],
    ),
  );
}

class VerifiedPill extends StatelessWidget {
  const VerifiedPill({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(color: C.greenBg, borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_rounded, size: 14, color: Color(0xFF135C32)),
        const SizedBox(width: 4),
        Txt.bold(context.t('verified'), size: 12, color: const Color(0xFF135C32)),
      ],
    ),
  );
}

class Empty extends StatelessWidget {
  const Empty(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Box(
    pad: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
    child: Column(
      children: [
        Icon(icon, size: 34, color: C.mute),
        const SizedBox(height: 10),
        Txt.mute(context.t('nothing')),
      ],
    ),
  );
}

class PinScreen extends StatefulWidget {
  const PinScreen({super.key});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> with PinState<PinScreen> {
  late final int _amount = context.act.transfer?.amount ?? 0;

  @override
  Future<void> filled(String pin) => context.act.enterPin(pin);

  @override
  Widget build(BuildContext context) {
    final f = context.f;
    return Frame(
      body: Column(
        children: [
          Txt.title(context.t('pin_t'), align: TextAlign.center),
          gap8,
          Txt.mute(context.t('pin_b', {'n': money(_amount)}), align: TextAlign.center),
          dots(),
          LockLine(f.pinLock),
          gap14,
          if (f.busy) const CircularProgressIndicator(color: C.vivid) else const MsgBox(),
        ],
      ),
      foot: keys(),
    );
  }
}

class DoneScreen extends StatelessWidget {
  const DoneScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.f.transfer;
    if (t == null) return const Frame(body: SizedBox());
    return Frame(
      head: const SizedBox(height: 24),
      body: Column(
        children: [
          const Mark(Icons.check_rounded, color: C.green, back: C.greenBg, top: 24),
          Txt.title(context.t('done_t'), align: TextAlign.center),
          Txt('${money(t.amount)} ${context.t('mmk')}', size: 29, w: FontWeight.w800, align: TextAlign.center),
          gap14,
          const MsgBox(),
          Rows([
            KeyValue(context.t('sent_to'), '${t.toName}\n${t.to}'),
            if (t.note.isNotEmpty) KeyValue(context.t('note_l'), t.note),
            if (t.completedAt != null) KeyValue(context.t('time_l'), whenText(t.completedAt!)),
            KeyValue(context.t('code_l'), t.id),
          ]),
        ],
      ),
      foot: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Btn(context.t('to_home'), () => context.act.tab(Screen.home)),
          const SizedBox(height: 10),
          Btn(context.t('again'), context.act.openTransfer, line: true),
        ],
      ),
    );
  }
}

class StatementScreen extends StatelessWidget {
  const StatementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f, all = f.statementIn + f.statementOut;
    final days = <String, List<Txn>>{};
    for (final t in f.statement) {
      (days[whenText(t.at).substring(0, 10)] ??= []).add(t);
    }
    String part(int n) => all == 0 ? '' : ' · ${(n / all * 100).round()}%';
    return Frame(
      title: context.t('statement_t'),
      tabs: true,
      onRefresh: context.act.loadStatement,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _periods(context, f),
          gap14,
          const MsgBox(),
          if (f.direction == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Donut(f.statementOut, f.statementIn),
                  const SizedBox(width: 20),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _legend(
                          C.vivid,
                          '${context.t('out')}${part(f.statementOut)}',
                          '${money(f.statementOut)} ${context.t('mmk')}',
                        ),
                        gap14,
                        _legend(
                          C.soft,
                          '${context.t('in')}${part(f.statementIn)}',
                          '${money(f.statementIn)} ${context.t('mmk')}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Wrap(
            spacing: 8,
            children: [
              for (final (v, k) in const [(null, 'all'), ('in', 'in'), ('out', 'out')])
                ChoiceChip(
                  selected: f.direction == v,
                  onSelected: (_) => context.act.showDirection(v),
                  showCheckmark: false,
                  selectedColor: C.orange,
                  backgroundColor: C.white,
                  side: BorderSide(color: f.direction == v ? C.orange : const Color(0xFFE8D3C6)),
                  shape: const StadiumBorder(),
                  label: Txt.bold(context.t(k), size: 14, color: f.direction == v ? C.white : C.ink),
                ),
            ],
          ),
          if (f.statement.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: f.busy ? const SizedBox() : const Empty(Icons.receipt_long_outlined),
            )
          else
            for (final d in days.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 14, 0, 6),
                child: Txt(d.key, size: 13, w: FontWeight.w600, color: C.mute),
              ),
              Rows([for (final t in d.value) TxnRow(t, time: true)]),
            ],
        ],
      ),
    );
  }

  static Widget _periods(BuildContext context, AppFlow f) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0xFFF6E8DF), borderRadius: BorderRadius.circular(13)),
    child: Row(
      children: [
        for (final p in Period.values)
          Expanded(
            child: Material(
              color: f.period == p ? C.white : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => context.act.showPeriod(p),
                child: SizedBox(
                  height: 44,
                  child: Center(
                    child: Txt.bold(
                      context.t(p.name),
                      size: 14,
                      lines: 1,
                      color: f.period == p ? C.orange : const Color(0xFF5E4E46),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  static Widget _legend(Color c, String name, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        margin: const EdgeInsets.only(top: 5, right: 8),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4)),
      ),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Txt(name, size: 13.5),
            Txt(value, w: FontWeight.w700),
          ],
        ),
      ),
    ],
  );
}

class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final _number = TextEditingController(), _name = TextEditingController();

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    FocusScope.of(context).unfocus();
    final flow = context.act;
    await flow.addPerson(_number.text, _name.text);
    if (mounted && (flow.msg?.good ?? false)) {
      _number.clear();
      _name.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = context.f;
    return Frame(
      title: context.t('people_t'),
      tabs: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MsgBox(),
          if (f.people.isEmpty)
            const Empty(Icons.people_outline_rounded)
          else
            Rows([
              for (final p in f.people)
                InkWell(
                  onTap: () => context.act.openTransfer(to: p),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                    child: Row(
                      children: [
                        Avatar(p.label),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Txt.bold(p.label, lines: 1),
                              Txt(
                                p.label == p.holder ? p.number : '${p.holder} · ${p.number}',
                                size: 13,
                                color: C.mute,
                                lines: 1,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => context.act.removePerson(p),
                          tooltip: '${context.t('remove')} ${p.label}',
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFF7A675C)),
                        ),
                      ],
                    ),
                  ),
                ),
            ]),
          gap22,
          Txt.bold(context.t('add_new'), size: 16),
          gap8,
          Box(
            pad: const EdgeInsets.fromLTRB(16, 2, 16, 16),
            child: Column(
              children: [
                Field(context.t('to_l'), _number, number: true, max: 24),
                Field(context.t('nick_l'), _name, max: 40),
                gap14,
                Btn(context.t('save_btn'), _add),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

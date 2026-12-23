import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';

import 'money.dart' show Empty;
import 'parts.dart';

/// On the home screen. The dot means that something has not been looked at.
class BellButton extends StatelessWidget {
  const BellButton({super.key});

  @override
  Widget build(BuildContext context) {
    final n = context.f.unseen, name = context.t('notices');
    return Semantics(
      button: true,
      label: n == 0 ? name : '$name, ${context.t('n_new', {'n': n})}',
      child: Material(
        color: C.white,
        shape: const CircleBorder(side: BorderSide(color: Color(0xFFEBD5C8))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: context.act.openNotices,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              children: [
                const Center(child: Icon(Icons.notifications_none_rounded, size: 26, color: C.ink)),
                if (n > 0)
                  Positioned(
                    right: 11,
                    top: 10,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: C.vivid,
                        shape: BoxShape.circle,
                        border: Border.all(color: C.white, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The latest twenty transactions.
/// When the backend gets notifications of its own, only this screen and `openNotices` change.
class NoticesScreen extends StatelessWidget {
  const NoticesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f, act = context.act;
    final days = <String, List<Widget>>{};
    for (final (i, t) in f.recent.indexed) {
      (days[whenText(t.at).substring(0, 10)] ??= []).add(_line(context, t, fresh: i < f.newNotices));
    }
    return Frame(
      title: context.t('notices'),
      tabs: true,
      onRefresh: act.refreshNotices,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MsgBox(),
          if (f.recent.isEmpty) const Empty(Icons.notifications_none_rounded),
          for (final d in days.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 10, 0, 6),
              child: Txt(d.key, size: 13, w: FontWeight.w600, color: C.mute),
            ),
            Rows(d.value),
          ],
        ],
      ),
    );
  }

  static Widget _line(BuildContext context, Txn t, {required bool fresh}) => ColoredBox(
    color: fresh ? const Color(0xFFFFF3EA) : C.white,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Avatar(
            '',
            icon: t.isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
            color: t.isIn ? C.green : C.orange,
            back: t.isIn ? C.greenBg : C.tile,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.bold(context.t(t.isIn ? 'n_in' : 'n_out', {'n': money(t.amount)})),
                Txt([t.counterparty, if (t.note.isNotEmpty) t.note].join(' · '), size: 13, color: C.mute, lines: 1),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            children: [
              Txt.mute(whenText(t.at).substring(11), size: 13),
              if (fresh)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: const BoxDecoration(color: C.vivid, shape: BoxShape.circle),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

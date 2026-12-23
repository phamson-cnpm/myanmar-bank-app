import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';

import 'parts.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f, me = f.me, act = context.act;
    if (me == null) return const Frame(body: SizedBox());
    return Frame(
      tabs: true,
      onRefresh: act.refresh,
      head: const SizedBox(),
      body: Column(
        children: [
          Stack(
            children: [
              SizedBox(
                width: double.infinity,
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Avatar(me.fullName ?? '', size: 92),
                    const SizedBox(height: 12),
                    Txt(me.fullName ?? '', size: 22, w: FontWeight.w700, align: TextAlign.center),
                    Txt.mute(maskPhone(me.phone), size: 16),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _badge(
                          Icons.badge_outlined,
                          context.t('nrc_ok'),
                          const Color(0xFF8F3400),
                          const Color(0xFFFFE4D1),
                        ),
                        _badge(Icons.face_rounded, context.t('face_ok'), const Color(0xFF135C32), C.greenBg),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                left: -12,
                top: 0,
                child: IconButton(
                  onPressed: act.back,
                  tooltip: context.t('back'),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 21, color: C.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const MsgBox(),
          SettingGroup([
            Setting(
              Icons.badge_outlined,
              context.t('profile_t'),
              under: context.t('details_s'),
              onTap: () => act.open(Screen.details),
            ),
            Setting(
              Icons.speed_rounded,
              context.t('limits'),
              under: context.t('limits_s', {'a': money(me.dailyLimit), 'b': money(me.faceFrom)}),
            ),
          ]),
          SettingGroup([
            Setting(
              Theme.of(context).platform == TargetPlatform.iOS ? Icons.face_rounded : Icons.fingerprint_rounded,
              context.t('bio_l'),
              under: context.t('bio_b'),
              onTap: act.toggleBio,
              on: f.bioOn,
            ),
            Setting(Icons.key_rounded, context.t('q_pin'), onTap: () => act.open(Screen.changePin)),
            Setting(Icons.phone_iphone_rounded, context.t('changephone_t'), onTap: act.openChangePhone),
          ]),
          SettingGroup([
            Setting(
              Icons.language_rounded,
              context.t('language'),
              value: _languages[f.lang],
              onTap: () => _askLanguage(context),
            ),
          ]),
          SettingGroup([
            Setting(Icons.logout_rounded, context.t('logout'), onTap: act.logout),
            Setting(
              Icons.phonelink_lock_rounded,
              context.t('logout_all'),
              under: context.t('all_s'),
              onTap: () => _askAll(context),
            ),
          ]),
        ],
      ),
    );
  }

  static const _languages = {'en': 'English', 'my': 'မြန်မာ'};

  static Widget _badge(IconData icon, String label, Color ink, Color back) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(9)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Icon(icon, size: 17, color: ink),
        ),
        Flexible(child: Txt.bold(label, size: 13.5, color: ink)),
      ],
    ),
  );

  static Future<void> _askLanguage(BuildContext context) async {
    final act = context.act;
    final to = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: C.white,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.bold(text(act.lang, 'lang_t'), size: 20),
              gap8,
              for (final e in _languages.entries)
                Semantics(
                  selected: e.key == act.lang,
                  button: true,
                  child: InkWell(
                    onTap: () => Navigator.of(sheet).pop(e.key),
                    child: SizedBox(
                      height: 58,
                      child: Row(
                        children: [
                          Expanded(child: Txt(e.value, size: 17, w: FontWeight.w500)),
                          if (e.key == act.lang) const Icon(Icons.check_rounded, color: C.orange),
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
    if (to != null && to != act.lang) await act.setLang(to);
  }

  static Future<void> _askAll(BuildContext context) async {
    final act = context.act, lang = act.lang;
    final yes = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: C.white,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.bold(text(lang, 'logout_all'), size: 20),
              gap8,
              Txt.mute(text(lang, 'logout_all_q')),
              gap14,
              Row(
                children: [
                  Expanded(child: Btn(text(lang, 'cancel'), () => Navigator.of(sheet).pop(false), line: true)),
                  const SizedBox(width: 10),
                  Expanded(child: Btn(text(lang, 'logout'), () => Navigator.of(sheet).pop(true))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (yes ?? false) await act.logout(everywhere: true);
  }
}

/// White card with rows, as the settings of a phone.
class SettingGroup extends StatelessWidget {
  const SettingGroup(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Box(
      pad: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (final (i, c) in children.indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, indent: 58, endIndent: 16, color: C.line),
            c,
          ],
        ],
      ),
    ),
  );
}

/// One row. With [on] it is a switch, without [onTap] it only tells something.
class Setting extends StatelessWidget {
  const Setting(this.icon, this.title, {super.key, this.under, this.value, this.onTap, this.on});
  final IconData icon;
  final String title;
  final String? under, value;
  final VoidCallback? onTap;
  final bool? on;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 12, 14, 12),
        child: Row(
          children: [
            Icon(icon, size: 25, color: C.vivid),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt(title, size: 16, w: FontWeight.w500),
                  if (under != null) Txt.mute(under!, size: 13.5),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (value != null) Txt.mute(value!),
            if (on != null)
              Switch(
                value: on!,
                onChanged: (_) => onTap?.call(),
                activeTrackColor: C.orange,
                thumbIcon: WidgetStateProperty.resolveWith(
                  (states) => Icon(states.contains(WidgetState.selected) ? Icons.check_rounded : Icons.close_rounded),
                ),
              )
            else if (onTap != null)
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF8A7A71)),
          ],
        ),
      ),
    ),
  );
}

/// View only: changes go through the bank.
class DetailsScreen extends StatelessWidget {
  const DetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.f.me;
    if (me == null) return const Frame(body: SizedBox());
    return Frame(
      title: context.t('profile_t'),
      tabs: true,
      body: Column(
        children: [
          Rows([
            KeyValue(context.t('name'), me.fullName),
            KeyValue(context.t('phone_f'), prettyPhone(me.phone)),
            KeyValue(context.t('nrc_no'), me.nrc),
            KeyValue(context.t('dob'), me.dob == null ? null : prettyDob(me.dob!)),
            KeyValue(context.t('domicile'), me.domicile),
            KeyValue(context.t('occupation'), me.occupation),
          ]),
          const SizedBox(height: 12),
          Txt.mute(context.t('wrong_info'), size: 14, align: TextAlign.center),
        ],
      ),
    );
  }
}

class ChangePinScreen extends StatefulWidget {
  const ChangePinScreen({super.key});

  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> with PinState<ChangePinScreen> {
  String? _old, _first, _err;

  @override
  Future<void> filled(String pin) async {
    if (_old == null) {
      setState(() {
        _old = pin;
        _err = null;
      });
    } else if (_first == null) {
      setState(() {
        _first = pin;
        _err = null;
      });
    } else if (_first != pin) {
      setState(() {
        _first = null;
        _err = 'pin_differs';
      });
    } else {
      await context.act.changePin(_old!, pin);
      if (mounted) setState(() => _old = _first = null);
    }
  }

  @override
  Widget build(BuildContext context) => Frame(
    title: context.t('changepin_t'),
    body: Column(
      children: [
        gap14,
        Txt.title(
          context.t(_old == null ? 'cur_pin' : (_first == null ? 'newpin_t' : 'newpin_again')),
          align: TextAlign.center,
        ),
        dots(),
        LockLine(context.f.pinLock),
        gap14,
        MsgBox(own: _err),
      ],
    ),
    foot: keys(),
  );
}

class ChangePhoneScreen extends StatefulWidget {
  const ChangePhoneScreen({super.key});

  @override
  State<ChangePhoneScreen> createState() => _ChangePhoneScreenState();
}

class _ChangePhoneScreenState extends State<ChangePhoneScreen> with PinState<ChangePhoneScreen> {
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Future<void> filled(String pin) => context.act.sendCode(_phone.text, pin: pin);

  @override
  Widget build(BuildContext context) => Frame(
    title: context.t('changephone_t'),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.mute(context.t('changephone_b')),
        Field(
          context.t('new_number'),
          _phone,
          number: true,
          hint: '09 779 999 999',
          icon: Icons.phone_iphone_rounded,
          max: 20,
        ),
        gap22,
        Center(child: Txt.mute(context.t('your_pin'))),
        dots(),
        Center(child: LockLine(context.f.pinLock)),
        gap14,
        const MsgBox(),
      ],
    ),
    foot: keys(),
  );
}

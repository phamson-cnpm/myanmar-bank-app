import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'parts.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Expanded(
          flex: 9,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
            child: DecoratedBox(
              decoration: const BoxDecoration(gradient: C.card),
              child: CustomPaint(
                painter: const WavesPainter(),
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(22, 10, 16, 0),
                        child: Row(
                          children: [
                            Expanded(child: Brand(light: true)),
                            LangSwitch(),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _plate(Icons.badge_outlined, 116),
                              const SizedBox(width: 18),
                              _plate(Icons.face_retouching_natural_outlined, 116),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          flex: 11,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Txt.title(context.t('welcome_t')),
                          gap8,
                          Txt.mute(context.t('welcome_b')),
                          gap14,
                          const MsgBox(),
                        ],
                      ),
                    ),
                  ),
                  Btn(context.t('open_account'), () => context.act.askPhone(Purpose.register)),
                  const SizedBox(height: 10),
                  Btn(context.t('have_account'), () => context.act.open(Screen.login), line: true),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  static Widget _plate(IconData icon, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: const Color(0xFFFFF7F2),
      borderRadius: BorderRadius.circular(30),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10))],
    ),
    child: Icon(icon, size: size * .52, color: C.vivid),
  );
}

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  late final _phone = TextEditingController(
    // Forgot the PIN: the number is known already.
    text: context.act.purpose == Purpose.reset && context.act.phone != null ? prettyPhone(context.act.phone!) : '',
  );

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Frame(
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Txt.title(context.t('phone_t')),
        gap8,
        Txt.mute(context.t('phone_b')),
        Field(
          context.t('phone_l'),
          _phone,
          number: true,
          hint: '09 771 234 567',
          icon: Icons.phone_iphone_rounded,
          max: 20,
        ),
        gap14,
        const MsgBox(),
      ],
    ),
    foot: Btn(context.t('send_code'), () {
      FocusScope.of(context).unfocus();
      context.act.sendCode(_phone.text);
    }),
  );
}

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> with PinState<OtpScreen> {
  @override
  Future<void> filled(String pin) => context.act.enterCode(pin);

  @override
  Widget build(BuildContext context) {
    final o = context.f.otp;
    return Frame(
      body: Column(
        children: [
          Txt.title(context.t('otp_t'), align: TextAlign.center),
          gap8,
          if (o != null) Txt.mute(context.t('otp_b', {'phone': prettyPhone(o.phone)}), align: TextAlign.center),
          dots(),
          if (o?.demoOtp != null)
            Txt.mute(context.t('otp_demo', {'code': o!.demoOtp!}), size: 14, align: TextAlign.center),
          gap14,
          const MsgBox(),
          if (o != null)
            Countdown(
              o.resendAt,
              (d) => Txt.mute(context.t('resend_in', {'s': d.inSeconds + 1})),
              over: Btn(context.t('resend'), context.act.resend, plain: true),
            ),
        ],
      ),
      foot: keys(),
    );
  }
}

/// Twice the same six digits. Shared by a new PIN and a changed one.
class NewPinScreen extends StatefulWidget {
  const NewPinScreen({super.key});

  @override
  State<NewPinScreen> createState() => _NewPinScreenState();
}

class _NewPinScreenState extends State<NewPinScreen> with PinState<NewPinScreen> {
  String? _first, _err;

  @override
  Future<void> filled(String pin) async {
    if (_first == null) {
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
      await context.act.setPin(pin);
      if (mounted) setState(() => _first = null);
    }
  }

  @override
  Widget build(BuildContext context) => Frame(
    body: Column(
      children: [
        Txt.title(context.t(_first == null ? 'newpin_t' : 'newpin_again'), align: TextAlign.center),
        gap8,
        Txt.mute(context.t('newpin_b'), align: TextAlign.center),
        dots(),
        gap14,
        MsgBox(own: _err),
      ],
    ),
    foot: keys(),
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.lock = false});

  /// Drawn over the open screen after five minutes away.
  final bool lock;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with PinState<LoginScreen> {
  final _phone = TextEditingController();
  bool _keys = false;

  /// A number that this phone has not seen before.
  bool _other(AppFlow f) => !widget.lock && (f.phone == null || f.stack.first == Screen.welcome);

  @override
  void initState() {
    super.initState();
    // Locked while in use: ask at once. On the first screen the customer presses the button.
    if (!widget.lock) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.act.bioReady) context.act.unlockWithBio();
    });
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Future<void> filled(String pin) =>
      _other(context.act) ? context.act.loginAs(_phone.text, pin) : context.act.login(pin);

  @override
  Widget build(BuildContext context) => _other(context.f) ? _newHere(context) : _knownHere(context);

  Widget _newHere(BuildContext context) => Frame(
    title: context.t('login_t'),
    body: Column(
      children: [
        Field(
          context.t('phone_l'),
          _phone,
          number: true,
          hint: '09 771 234 567',
          icon: Icons.phone_iphone_rounded,
          max: 20,
        ),
        gap14,
        Txt.mute(context.t('login_b'), align: TextAlign.center),
        dots(),
        LockLine(context.f.pinLock),
        gap14,
        const MsgBox(),
      ],
    ),
    foot: Column(
      mainAxisSize: MainAxisSize.min,
      children: [keys(), Btn(context.t('forgot'), () => context.act.askPhone(Purpose.reset), plain: true)],
    ),
  );

  /// The phone knows who used it last: name, PIN with Face ID beside it, and the QR codes.
  Widget _knownHere(BuildContext context) {
    final f = context.f, name = f.myName, below = MediaQuery.paddingOf(context).bottom;
    // The code was read, or "Transfer" was pressed: the PIN comes next.
    final next = (f.msg?.good ?? false) && !f.bioReady;
    final typing = _keys || pin.isNotEmpty || widget.lock || name == null || next;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            _hero(context, f, small: typing),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _field(context, f, on: typing)),
                        if (f.bioHere) ...[const SizedBox(width: 12), _bio(context)],
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (f.pinLock == null)
                      const MsgBox()
                    else
                      Countdown(f.pinLock!, (_) => LockLine(f.pinLock), over: const MsgBox()),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Btn(context.t('forgot'), () => context.act.askPhone(Purpose.reset), plain: true),
                          if (!widget.lock) Btn(context.t('other_number'), context.act.useAnotherNumber, plain: true),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (typing)
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: C.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                  boxShadow: [BoxShadow(color: Color(0x1F783C18), blurRadius: 26, offset: Offset(0, -8))],
                ),
                child: Padding(padding: EdgeInsets.fromLTRB(20, 14, 20, below < 8 ? 14 : below + 6), child: keys()),
              )
            else
              const _Shortcuts(),
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context, AppFlow f, {required bool small}) {
    final name = f.myName, side = small ? CrossAxisAlignment.start : CrossAxisAlignment.center;
    final who = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: side,
      children: [
        Txt(context.t(name == null ? 'login_t' : 'hello_u')),
        if (name != null)
          Txt(name, size: small ? 20 : 23, w: FontWeight.w700, lines: 2, align: small ? null : TextAlign.center),
        Txt(maskPhone(f.phone ?? '')),
      ],
    );
    final face = Container(
      padding: const EdgeInsets.all(5),
      decoration: const BoxDecoration(color: Color(0x47FFFFFF), shape: BoxShape.circle),
      child: Avatar(name ?? '', size: small ? 56 : 82, back: C.white),
    );
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: C.card),
        child: CustomPaint(
          painter: const WavesPainter(),
          child: SafeArea(
            bottom: false,
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: C.white),
              child: Column(
                children: [
                  BrandBar(light: true, langs: !widget.lock),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, small ? 4 : 14, 20, small ? 16 : 24),
                    child: SizedBox(
                      width: double.infinity,
                      child: small
                          ? Row(
                              children: [
                                face,
                                const SizedBox(width: 14),
                                Expanded(child: who),
                              ],
                            )
                          : Column(children: [face, const SizedBox(height: 10), who]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(BuildContext context, AppFlow f, {required bool on}) => Semantics(
    button: true,
    label: context.t('login_b'),
    child: Material(
      color: C.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: on ? C.vivid : const Color(0xFFE3D2C7), width: on ? 1.6 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _keys = true),
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              const SizedBox(width: 14),
              const Icon(Icons.lock_outline_rounded, size: 21, color: Color(0xFF8A7A71)),
              const SizedBox(width: 12),
              Expanded(child: pin.isEmpty ? Txt.mute(context.t('login_b')) : dots(field: true)),
              if (f.busy)
                const Padding(
                  padding: EdgeInsets.only(right: 14),
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.4, color: C.vivid),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  /// Always there on a phone that can do it. When it cannot be used yet, pressing it tells why.
  static Widget _bio(BuildContext context) => Tooltip(
    message: context.t('unlock_bio'),
    child: Container(
      width: 60,
      height: 60,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(gradient: C.card, borderRadius: BorderRadius.circular(15)),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: context.act.unlockWithBio,
          child: Icon(
            Theme.of(context).platform == TargetPlatform.iOS ? Icons.face_rounded : Icons.fingerprint_rounded,
            size: 34,
            color: C.white,
          ),
        ),
      ),
    ),
  );
}

/// What a customer can reach before signing in. Only "My QR" opens without the PIN.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final act = context.act, below = MediaQuery.paddingOf(context).bottom;
    Widget item(IconData icon, String key, VoidCallback onTap) => Expanded(
      child: InkResponse(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Icon(icon, size: 26, color: C.vivid),
            const SizedBox(height: 3),
            Txt(context.t(key), size: 13, w: FontWeight.w600, lines: 1),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
    return SizedBox(
      height: 112 + below,
      child: Stack(
        children: [
          Positioned.fill(
            top: 30,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: C.white,
                border: Border(top: BorderSide(color: C.line)),
              ),
              child: Padding(
                padding: EdgeInsets.only(bottom: below),
                child: Row(
                  children: [
                    item(Icons.qr_code_2_rounded, 'my_qr', () => act.openQr(mine: true)),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Txt(context.t('scan_qr'), size: 13, w: FontWeight.w600, lines: 1),
                        ),
                      ),
                    ),
                    item(Icons.swap_horiz_rounded, 'q_transfer', act.transferAfterSignIn),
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
                  onTap: () => act.openQr(mine: false),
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

class OfferBioScreen extends StatelessWidget {
  const OfferBioScreen({super.key});

  @override
  Widget build(BuildContext context) => Frame(
    head: const SizedBox(height: 52),
    body: Column(
      children: [
        Mark(Theme.of(context).platform == TargetPlatform.iOS ? Icons.face_rounded : Icons.fingerprint_rounded),
        Txt.title(context.t('bio_t'), align: TextAlign.center),
        gap8,
        Txt.mute(context.t('bio_b'), align: TextAlign.center),
        gap14,
        const MsgBox(),
      ],
    ),
    foot: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Btn(context.t('bio_yes'), () => context.act.answerBio(true)),
        gap8,
        Btn(context.t('bio_no'), () => context.act.answerBio(false), plain: true),
      ],
    ),
  );
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context) => Frame(
    body: Column(
      children: [
        const Mark(Icons.lock_outline_rounded, color: C.red, back: C.redBg, top: 90),
        Txt.title(context.t('blocked_t'), align: TextAlign.center),
        gap8,
        Txt.mute(context.t('blocked_b'), align: TextAlign.center),
      ],
    ),
    foot: Btn(context.t('other_number'), context.act.useAnotherNumber, line: true),
  );
}

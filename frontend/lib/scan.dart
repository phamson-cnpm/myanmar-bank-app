import 'dart:async';
import 'dart:math' as math;

import 'package:bank_core/bank_core.dart';
import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'camera.dart';
import 'parts.dart';

/// The live scan. The server is asked about each picture whether the person does what the ring shows, and only then
/// comes the next step. At the end the pictures that passed are judged all together. See `AppFlow.scan`.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.kyc});

  /// For opening an account. Otherwise for the PIN, the phone number or a large transfer.
  final bool kyc;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with TickerProviderStateMixin {
  static const _glide = Duration(milliseconds: 650);
  final _cam = GlobalKey<CameraBoxState>();

  /// How many steps are done, how far the ring leans (-1 left, 1 right), how much the ring swells for "move closer",
  /// and the breath of the ring.
  late final _bar = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);
  late final _lean = AnimationController(vsync: this, lowerBound: -1, value: 0, duration: _glide);
  late final _near = AnimationController(vsync: this, duration: _glide);
  late final _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 4900));

  late final AppFlow _flow;

  /// A large transfer: a plain oval frame, one look at the camera, and it starts by itself.
  late final bool _pay;
  late bool _tips = widget.kyc;
  bool _opening = false, _on = false, _hold = false, _good = false;
  int _step = -1;

  @override
  void initState() {
    super.initState();
    _flow = context.act..addListener(_follow);
    _pay = !widget.kyc && _flow.purpose == Purpose.transfer;
    if (_pay && _flow.msg == null && _flow.faceLock == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_start());
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _beat.stop();
    } else if (!_beat.isAnimating) {
      unawaited(_beat.repeat());
    }
  }

  @override
  void dispose() {
    _flow.removeListener(_follow);
    scheduleMicrotask(_flow.stopScan); // nothing is left to scan with
    for (final c in [_bar, _lean, _near, _beat]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Moves the ring along with the scan.
  void _follow() {
    final f = _flow, on = f.scanning, step = on ? f.step : -1, good = on && f.good;
    final hold = on && f.holding;
    if (on == _on && step == _step && hold == _hold && good == _good) return;
    // Felt while looking away from the screen: hold still, a step is done, or the next one begins.
    if (good && !_good) {
      unawaited(HapticFeedback.heavyImpact());
    } else if (hold && !_hold) {
      unawaited(HapticFeedback.lightImpact());
    } else if (on && step != _step) {
      unawaited(HapticFeedback.mediumImpact());
    }
    _on = on;
    _step = step;
    _hold = hold;
    _good = good;
    final what = on ? f.steps[step] : '';
    final side = switch (what) {
      'turn_left' => -1.0,
      'turn_right' => 1.0,
      _ => 0.0,
    };
    unawaited(_lean.animateTo(side, curve: Curves.easeInOut));
    unawaited(_near.animateTo(what == 'move_closer' ? 1.0 : 0.0, curve: Curves.easeInOut));
    final done = on ? (step + (good || hold ? 1 : 0)) / f.steps.length : 0.0;
    unawaited(
      _bar.animateTo(
        done,
        // Fills up as long as the person has to hold still.
        duration: hold ? f.pace.hold : Duration(milliseconds: on ? 450 : 0),
        curve: hold ? Curves.linear : Curves.easeOut,
      ),
    );
  }

  Future<void> _start() async {
    if (_opening || _flow.scanning || _flow.busy) return;
    setState(() {
      _tips = false;
      _opening = true;
    });
    // The camera may still be opening behind the tips.
    for (var i = 0; i < 40 && !(_cam.currentState?.ready ?? false); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;
    }
    setState(() => _opening = false);
    if (!(_cam.currentState?.ready ?? false)) return; // the camera says itself what is wrong
    await _flow.scan(() async => _cam.currentState?.frame());
    await _cam.currentState?.rest();
  }

  static IconData _icon(String key) => switch (key) {
    'turn_left' => Icons.arrow_back_rounded,
    'turn_right' => Icons.arrow_forward_rounded,
    'move_closer' => Icons.zoom_in_map_rounded,
    'step_ok' => Icons.check_rounded,
    _ => faceScan,
  };

  Widget _camera(CustomPainter painter) => CameraBox(
    key: _cam,
    front: true,
    quality: ResolutionPreset.high,
    onLost: _flow.stopScan,
    over: IgnorePointer(child: CustomPaint(painter: painter)),
  );

  /// While the server judges, there is no way back.
  static Widget? _head(AppFlow f, String title) =>
      f.busy ? SizedBox(height: 52, child: Center(child: Txt.bold(title, size: 17, lines: 1))) : null;

  Widget _forTransfer(BuildContext context, AppFlow f) {
    final sent = f.busy && f.judging, idle = !f.scanning && !f.busy && !_opening, ok = sent || f.good;
    final what = f.scanning ? f.steps[f.step] : 'straight', title = context.t('face_pay_t'), to = f.transfer;
    final say = sent
        ? 'checking_face'
        : f.good
        ? 'step_ok'
        : f.holding
        ? 'stay_so'
        : what == 'straight'
        ? 'pay_look'
        : what;
    final more = sent
        ? 'one_moment'
        : what.startsWith('turn')
        ? 'turn_slow'
        : 'stay_oval';
    return Frame(
      scroll: false,
      title: title,
      head: _head(f, title),
      body: Column(
        children: [
          Expanded(
            child: _camera(OvalPainter(bar: _bar, lean: _lean, near: _near, beat: _beat, on: !idle, ok: ok)),
          ),
          if (!idle || f.msg == null)
            Container(
              constraints: const BoxConstraints(minHeight: 112),
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
              child: Semantics(
                liveRegion: true,
                child: Column(
                  children: [
                    if (f.scanning && f.steps.length > 1)
                      Txt.bold(
                        context.t('scan_step', {'n': f.step + 1, 'm': f.steps.length}),
                        size: 13,
                        color: const Color(0xFF7A5A48),
                      ),
                    Txt(context.t(say), size: 24, w: FontWeight.w700, align: TextAlign.center),
                    const SizedBox(height: 4),
                    if (f.scanning && f.hint.isNotEmpty)
                      Txt.bold(context.t('h_${f.hint}'), size: 15, color: C.red, align: TextAlign.center)
                    else
                      Txt.mute(f.good || f.holding ? '' : context.t(more), size: 15, align: TextAlign.center),
                  ],
                ),
              ),
            ),
        ],
      ),
      foot: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (idle) const MsgBox(),
          if (to != null) _paying(context, to),
          if (idle) ...[const SizedBox(height: 10), _button(context, f)],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = context.f, sent = f.busy && f.judging, idle = !f.scanning && !f.busy && !_opening;
    if (_pay) return _forTransfer(context, f);
    final title = context.t(widget.kyc ? 'face_t' : 'face_pay_t');
    return Stack(
      children: [
        Positioned.fill(
          child: Frame(
            scroll: false,
            title: title,
            head: _head(f, title),
            body: _camera(RingPainter(bar: _bar, lean: _lean, near: _near, beat: _beat, sent: sent, good: f.good)),
            foot: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // A message says what to do itself. The two together would leave little room for the camera.
                if (idle && f.msg != null) const MsgBox() else _card(context, f, sent),
                if (idle && f.msg == null) const SizedBox(height: 10), // the message has a gap of its own
                if (idle) _button(context, f),
                if (idle && widget.kyc && f.msg?.key == 'p_not_verified')
                  Btn(context.t('retake_card'), f.retakeCard, plain: true),
              ],
            ),
          ),
        ),
        if (_tips && f.msg == null) Positioned.fill(child: _TipsSheet(_start, () => setState(() => _tips = false))),
      ],
    );
  }

  Widget _button(BuildContext context, AppFlow f) {
    if (f.canResend) return Btn(context.t('send_again'), f.sendFace);
    final go = Btn(context.t(f.msg != null ? 'try_again' : 'face_go'), _start);
    if (f.faceLock == null) return go;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LockLine(f.faceLock),
        gap8,
        Countdown(f.faceLock!, (_) => Btn(context.t('try_again'), _start, on: false), over: go),
      ],
    );
  }

  /// Who the money goes to stays in view while the face is checked.
  static Widget _paying(BuildContext context, Transfer t) => Box(
    pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    child: Row(
      children: [
        Avatar(t.toName, size: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Txt.mute(context.t('sending_to'), size: 12.5), Txt.bold(t.toName, lines: 1)],
          ),
        ),
        const SizedBox(width: 10),
        Txt('${money(t.amount)} ${context.t('mmk')}', size: 16, w: FontWeight.w700, color: C.orange),
      ],
    ),
  );

  /// What to do now, and what is wrong with it.
  static Widget _card(BuildContext context, AppFlow f, bool sent) {
    final what = f.scanning ? f.steps[f.step] : '', wait = !f.scanning && !sent && f.busy, ok = sent || f.good;
    final color = ok ? C.green : C.orange;
    final say = sent
        ? 'checking_face'
        : f.good
        ? 'step_ok'
        : f.holding
        ? 'stay_so'
        : f.scanning
        ? what
        : 'in_frame';
    final more = sent || wait
        ? 'one_moment'
        : switch (what) {
            '' => 'hold_still',
            'move_closer' => 'fill_oval',
            'turn_left' || 'turn_right' => 'turn_slow',
            _ => 'stay_oval',
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: C.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: C.line),
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 62,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: f.good || f.holding
                      ? 1
                      : f.scanning || f.busy
                      ? null
                      : 0,
                  strokeWidth: 5,
                  color: color,
                  backgroundColor: ok ? const Color(0xFFDDF1E5) : const Color(0xFFF6E4D9),
                ),
                Center(child: Icon(_icon(f.holding ? what : say), size: 28, color: color)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (f.scanning)
                    Txt.bold(
                      context.t('scan_step', {'n': f.step + 1, 'm': f.steps.length}),
                      size: 13,
                      color: const Color(0xFF7A5A48),
                    ),
                  Txt(context.t(say), size: 21, w: FontWeight.w700),
                  if (f.scanning && f.hint.isNotEmpty)
                    Txt.bold(context.t('h_${f.hint}'), size: 14, color: C.red)
                  else
                    Txt.mute(f.good || f.holding ? '' : context.t(more), size: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown once before the first scan.
class _TipsSheet extends StatelessWidget {
  const _TipsSheet(this.go, this.close);
  final VoidCallback go, close;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0x801F1613),
    child: Column(
      children: [
        Expanded(
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: close, child: const SizedBox.expand()),
        ),
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(20, 22, 20, math.max(MediaQuery.paddingOf(context).bottom, 8) + 12),
          decoration: const BoxDecoration(
            color: C.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Txt.bold(context.t('tips_t'), size: 20, align: TextAlign.center),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (icon, key) in const [
                    (Icons.wb_sunny_outlined, 'tip_light'),
                    (Icons.phone_iphone_rounded, 'tip_eye'),
                    (Icons.masks_outlined, 'tip_bare'),
                  ])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Column(
                          children: [
                            Avatar('', icon: icon, size: 68, color: C.vivid),
                            const SizedBox(height: 10),
                            Txt.bold(context.t(key), size: 13.5, align: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              gap22,
              Btn(context.t('face_go'), go),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The page with a slightly oval hole for the camera, for a large transfer. An arc runs around it while the server looks, and the whole ring is green
/// once it has seen enough. When the server asks for more than looking straight, the ring fills up step by step, gets
/// thicker on the side to turn to, and grows for "move closer".
/// Drawn in a space of 346 by 400 around the middle, and scaled to fit.
class OvalPainter extends CustomPainter {
  OvalPainter({
    required this.bar,
    required this.lean,
    required this.near,
    required this.beat,
    required this.on,
    required this.ok,
  }) : super(repaint: Listenable.merge([bar, lean, near, beat]));
  final Animation<double> bar, lean, near, beat;

  /// The server is looking; it has seen enough.
  final bool on, ok;

  static final _hole = Rect.fromCenter(center: Offset.zero, width: 268, height: 334);
  static final _ring = _hole.inflate(12);

  @override
  void paint(Canvas canvas, Size size) {
    final fit = math.min(size.width / 346, size.height / 400), side = lean.value;
    Paint pen(Color c, [double w = 8]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = c;

    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height / 2)
      ..scale(fit * (1 + near.value * .07))
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(const Rect.fromLTRB(-3000, -3000, 3000, 3000))
          ..addOval(_hole),
        Paint()..color = C.bg,
      )
      ..drawOval(_ring, pen(ok ? const Color(0xFF1F9B55) : const Color(0xFFF3DFD2)));
    if (on && !ok) {
      const top = -math.pi / 2;
      canvas.drawArc(_ring, top + 3 * 2 * math.pi * beat.value, 1.7, false, pen(C.vivid));
      if (bar.value > 0) canvas.drawArc(_ring, top, 2 * math.pi * bar.value, false, pen(C.orange));
      if (side.abs() > .1) {
        final half = .6 * side.abs();
        canvas.drawArc(_ring, (side > 0 ? 0 : math.pi) - half, 2 * half, false, pen(C.orange, 14));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OvalPainter oldDelegate) => oldDelegate.on != on || oldDelegate.ok != ok;
}

/// The page with an oval hole for the camera, and a ring of light around it. A part of the ring fills up with each step
/// that is done. It reaches out on the side to turn to, and swells for "move closer".
/// Drawn in a space of 374 by 436 around the middle, and scaled to fit.
class RingPainter extends CustomPainter {
  RingPainter({
    required this.bar,
    required this.lean,
    required this.near,
    required this.beat,
    required this.sent,
    this.good = false,
  }) : super(repaint: Listenable.merge([bar, lean, near, beat]));
  final Animation<double> bar, lean, near, beat;
  final bool sent;

  /// A step was done just now: what is full turns green for a moment.
  final bool good;

  static const _marks = 84, _rx = 134.0, _ry = 180.0;
  static final _hole = Rect.fromCenter(center: Offset.zero, width: 252, height: 344);

  @override
  void paint(Canvas canvas, Size size) {
    final fit = math.min(size.width / 374, size.height / 436), side = lean.value, close = near.value;
    final turn = 2 * math.pi * beat.value;
    final deep = sent ? const Color(0xFF1B7F45) : const Color(0xFFCF4A00);
    final bright = sent ? const Color(0xFF38B871) : const Color(0xFFFF8A3D);
    Paint pen(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = c;

    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height / 2)
      ..scale(fit)
      // Outside the hole: the page, and a glow on the side to turn to.
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(const Rect.fromLTRB(-3000, -3000, 3000, 3000))
          ..addOval(_hole),
      )
      ..drawRect(const Rect.fromLTRB(-3000, -3000, 3000, 3000), Paint()..color = C.bg)
      ..translate(side * 105, 0)
      ..scale(1, 250 / 205);
    final glow = Rect.fromCircle(center: Offset.zero, radius: 205);
    final strong = .55 * (sent ? .8 : .35 + .5 * math.max(side.abs(), close));
    canvas
      ..drawCircle(
        Offset.zero,
        205,
        Paint()
          ..shader = RadialGradient(
            colors: [
              bright.withValues(alpha: strong),
              bright.withValues(alpha: 0),
            ],
          ).createShader(glow),
      )
      ..restore();

    canvas.drawOval(_hole.inflate(4), pen(C.white, 8));

    final rest = Path(), lit = Path(), full = sent ? 1.0 : bar.value;
    for (var i = 0; i < _marks; i++) {
      final a = i / _marks * 2 * math.pi - math.pi / 2, c = math.cos(a), s = math.sin(a);
      final l = math.sqrt(_ry * _ry * c * c + _rx * _rx * s * s), nx = _ry * c / l, ny = _rx * s / l;
      final out = side.abs() > .15 ? math.pow(math.max(0, c * side), 3) * (24 + 6 * math.sin(7 * turn + i * .9)) : 0.0;
      final h = 10 + 2.2 * math.sin(3 * turn + i * .52) + close * (9 + 5 * math.sin(6 * turn + i * .7)) + out;
      final x = _rx * c + nx * 9, y = _ry * s + ny * 9;
      (i / _marks < full || out > 6 ? lit : rest)
        ..moveTo(x, y)
        ..lineTo(x + nx * h, y + ny * h);
    }
    canvas
      ..drawPath(rest, pen(const Color(0xFFEBCFBE), 4.5))
      ..drawPath(
        lit,
        good
            ? pen(const Color(0xFF1F9B55), 4.5)
            : (pen(deep, 4.5)
                ..shader = LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [deep, bright],
                ).createShader(const Rect.fromLTRB(-150, -200, 150, 200))),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(RingPainter oldDelegate) => oldDelegate.sent != sent || oldDelegate.good != good;
}

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:bank_core/bank_core.dart';
import 'package:camera/camera.dart' show ResolutionPreset;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'camera.dart';
import 'device.dart';
import 'parts.dart';

/// The live scan. For the account check it records one mp4. For the PIN, the phone number and large transfers
/// it takes one photo for each move, as the guide asks.
///
/// A ring of light around the oval shows where to look. It follows the script, not the face: only the server judges
/// the scan.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.video});
  final bool video;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with TickerProviderStateMixin {
  static const _glide = Duration(milliseconds: 650);
  final _cam = GlobalKey<CameraBoxState>();

  /// How far the scan is, how far the dot leans (-1 left, 1 right), how much the ring swells for "move closer",
  /// and the breath of the ring.
  late final _bar = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);
  late final _lean = AnimationController(vsync: this, lowerBound: -1, value: 0, duration: _glide);
  late final _near = AnimationController(vsync: this, duration: _glide);
  late final _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 4900));

  late bool _tips = widget.video;
  bool _opening = false, _sending = false;
  int _run = 0;
  ScanCue? _cue;

  /// When the cue on now began, which step it belongs to, and how many steps there are.
  Duration _from = Duration.zero;
  int _step = 1, _steps = 4;
  String? _err;

  /// Recorded, but the answer never came: it can go again while the challenge lasts.
  String? _kept, _keptFor;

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
    _run++;
    for (final c in [_bar, _lean, _near, _beat]) {
      c.dispose();
    }
    if (_kept != null) unawaited(deleteQuietly(_kept!));
    super.dispose();
  }

  void _guide(String? key) {
    final side = switch (key) {
      'turn_left' => -1.0,
      'turn_right' => 1.0,
      _ => 0.0,
    };
    unawaited(_lean.animateTo(side, curve: Curves.easeInOut));
    unawaited(_near.animateTo(key == 'move_closer' ? 1.0 : 0.0, curve: Curves.easeInOut));
  }

  void _rest() {
    _bar.stop();
    _bar.value = 0;
    _guide(null);
    _cue = null;
    _sending = false;
  }

  /// The camera was closed, or failed, in the middle of the scan.
  void _stop([String? why]) {
    _run++;
    if (!mounted) return;
    setState(() {
      _rest();
      _err = why;
    });
  }

  Future<void> _start() async {
    final flow = context.act;
    if (_cue != null || _opening || flow.busy) return;
    setState(() {
      _tips = false;
      _opening = true;
    });
    // The camera may still be opening behind the tips.
    for (var i = 0; i < 40 && !(_cam.currentState?.ready ?? false); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;
    }
    if (_cam.currentState?.ready ?? false) await _scan(flow);
    if (mounted) setState(() => _opening = false);
  }

  Future<void> _scan(AppFlow flow) async {
    final run = ++_run;
    await _drop();
    // A video that the server refused leaves its challenge usable.
    final old = flow.challenge;
    if (old == null || old.expiresAt.difference(flow.now()) < const Duration(seconds: 40)) {
      await (widget.video ? flow.startVideo() : flow.startPhotos());
    }
    final c = flow.challenge;
    if (c == null || !mounted || run != _run) return;
    final cues = widget.video ? videoCues(c.actions) : photoCues(c.actions), shots = <Uint8List>[];
    if (widget.video && !(await _cam.currentState?.record() ?? false)) return _stop('cam_error');
    if (!mounted || run != _run) return;
    _steps = c.actions.length + 1;
    var from = Duration.zero;
    _bar.duration = cueTotal(cues);
    unawaited(_bar.forward(from: 0));
    for (final (i, cue) in cues.indexed) {
      setState(() {
        _cue = cue;
        _from = from;
        // Looking straight again still belongs to the move before it.
        _step = (i > 0 && cue.move == 0 ? cues[i - 1].move : cue.move) + 1;
      });
      from += cue.length;
      _guide(cue.key);
      // Felt while looking away from the screen.
      unawaited(HapticFeedback.mediumImpact());
      await Future<void>.delayed(cue.length);
      if (!mounted || run != _run) return;
      if (cue.photo) {
        final b = await _cam.currentState?.photo();
        if (!mounted || run != _run) return;
        if (b == null) return _stop('cam_error');
        shots.add(b);
      }
    }
    if (!widget.video) {
      _sent();
      await flow.sendPhotos(shots);
      if (mounted) setState(_rest);
      return;
    }
    final path = await _cam.currentState?.stop();
    if (path == null) return _stop('cam_error');
    if (!mounted || run != _run) return deleteQuietly(path);
    _kept = path;
    _keptFor = c.id;
    await _send();
  }

  void _sent() {
    _guide(null);
    setState(() {
      _cue = null;
      _sending = true;
    });
  }

  /// The file goes to the server and is then deleted. It stays only while the answer is unknown.
  Future<void> _send() async {
    final flow = context.act, path = _kept;
    if (path == null) return;
    _err = null;
    _sent();
    await flow.sendVideo(await File(path).readAsBytes());
    if (mounted) setState(_rest);
    if (flow.msg?.key == 'net' && flow.challenge?.id == _keptFor) return;
    await _drop();
  }

  Future<void> _drop() async {
    final p = _kept;
    _kept = _keptFor = null;
    if (mounted) setState(() => _err = null);
    if (p != null) await deleteQuietly(p);
  }

  static IconData _icon(String key) => switch (key) {
    'turn_left' => Icons.arrow_back_rounded,
    'turn_right' => Icons.arrow_forward_rounded,
    'move_closer' => Icons.zoom_in_map_rounded,
    _ => Icons.face_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final f = context.f, cue = _cue, idle = cue == null && !f.busy && !_opening && !_sending;
    final title = context.t(widget.video ? 'face_t' : 'face_pay_t');
    final to = !widget.video && f.purpose == Purpose.transfer ? f.transfer : null;
    return Stack(
      children: [
        Positioned.fill(
          child: Frame(
            scroll: false,
            title: title,
            head: idle ? null : SizedBox(height: 52, child: Center(child: Txt.bold(title, size: 17, lines: 1))),
            body: Column(
              children: [
                if (to != null) _paying(context, to),
                Expanded(
                  child: CameraBox(
                    key: _cam,
                    front: true,
                    quality: widget.video ? ResolutionPreset.high : ResolutionPreset.veryHigh,
                    onLost: _stop,
                    over: IgnorePointer(
                      child: CustomPaint(
                        painter: RingPainter(bar: _bar, lean: _lean, near: _near, beat: _beat, sent: _sending),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            foot: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (idle) MsgBox(own: _err),
                _card(context, cue),
                if (idle) ...[const SizedBox(height: 10), _button(context, f)],
              ],
            ),
          ),
        ),
        if (_tips && f.msg == null) Positioned.fill(child: _TipsSheet(_start, () => setState(() => _tips = false))),
      ],
    );
  }

  Widget _button(BuildContext context, AppFlow f) {
    if (_kept != null && f.challenge?.id == _keptFor) return Btn(context.t('send_again'), _send);
    final go = Btn(context.t(_err != null || f.msg != null ? 'try_again' : 'face_go'), _start);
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
  static Widget _paying(BuildContext context, Transfer t) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
    child: Box(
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
    ),
  );

  /// What to do now, with how far this step is.
  Widget _card(BuildContext context, ScanCue? cue) {
    final wait = cue == null && (_sending || _opening || context.f.busy);
    final color = _sending ? C.green : C.orange;
    final say = _sending ? 'checking_face' : (cue?.key ?? 'in_frame');
    final more = _sending
        ? 'one_moment'
        : switch (cue?.key) {
            null => 'hold_still',
            'move_closer' => 'fill_oval',
            'turn_left' || 'turn_right' => 'follow_dot',
            _ => 'nose_dot',
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: C.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: C.line),
      ),
      child: AnimatedBuilder(
        animation: _bar,
        builder: (context, _) {
          final now = (_bar.duration ?? Duration.zero) * _bar.value;
          final part = cue == null ? 0.0 : (now - _from).inMilliseconds / cue.length.inMilliseconds;
          return Row(
            children: [
              SizedBox.square(
                dimension: 62,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: wait ? null : part.clamp(0.0, 1.0),
                      strokeWidth: 5,
                      color: color,
                      backgroundColor: const Color(0xFFF6E4D9),
                    ),
                    Center(child: Icon(_icon(say), size: 28, color: color)),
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
                      if (cue != null)
                        Row(
                          children: [
                            Expanded(
                              child: Txt.bold(
                                context.t('scan_step', {'n': _step, 'm': _steps}),
                                size: 13,
                                color: const Color(0xFF7A5A48),
                              ),
                            ),
                            if (widget.video) ...[
                              const Icon(Icons.fiber_manual_record_rounded, size: 13, color: Color(0xFFD92D20)),
                              const SizedBox(width: 4),
                              ExcludeSemantics(child: Txt.bold(clock(now), size: 13, color: const Color(0xFF7A5A48))),
                            ],
                          ],
                        ),
                      Txt(context.t(say), size: 21, w: FontWeight.w700),
                      Txt.mute(context.t(more), size: 14),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Shown once before the first recording.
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

/// The page with an oval hole for the camera, and a ring of light around it. The ring fills up as the scan goes on,
/// reaches out on the side to turn to, and swells for "move closer". Inside, a dot shows where the nose should be.
/// Drawn in a space of 374 by 436 around the middle, and scaled to fit.
class RingPainter extends CustomPainter {
  RingPainter({required this.bar, required this.lean, required this.near, required this.beat, required this.sent})
    : super(repaint: Listenable.merge([bar, lean, near, beat]));
  final Animation<double> bar, lean, near, beat;
  final bool sent;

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

    // The dot to follow, on a line that bends to the side.
    if (!sent) {
      final bend = 126 * math.sin(side * .5), at = Offset(bend * .675, 22);
      canvas
        ..save()
        ..clipPath(Path()..addOval(_hole))
        ..drawPath(
          Path()
            ..moveTo(0, -148)
            ..quadraticBezierTo(bend * 1.35, 22, 0, 192)
            ..moveTo(-113, 22)
            ..lineTo(113, 22),
          pen(const Color(0xB3FFFFFF), 2),
        )
        ..drawCircle(at, 17, Paint()..color = const Color(0x47FFFFFF))
        ..drawCircle(at, 17, pen(C.white, 2))
        ..drawCircle(at, 6, Paint()..color = C.white)
        ..restore();
    }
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
        pen(deep, 4.5)
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [deep, bright],
          ).createShader(const Rect.fromLTRB(-150, -200, 150, 200)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(RingPainter oldDelegate) => oldDelegate.sent != sent;
}

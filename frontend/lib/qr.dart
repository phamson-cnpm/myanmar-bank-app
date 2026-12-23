import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'parts.dart';

/// The camera over the whole screen, with the way to "My QR" and to a photo below. All of it works before signing in.
class QrScreen extends StatefulWidget {
  const QrScreen({super.key, this.demo = false});

  /// An emulator has no code to look at, so the demo can pretend.
  final bool demo;

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _beam;

  @override
  void initState() {
    super.initState();
    _beam = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
    unawaited(_beam.repeat(reverse: true));
  }

  @override
  void dispose() {
    _beam.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = context.f;
    return Frame(
      dark: true,
      scroll: false,
      title: context.t('scan_qr'),
      under: Stack(
        fit: StackFit.expand,
        children: [
          // Off while another screen is on top, so that the camera light goes out.
          if (f.screen == Screen.qr && !f.locked) _camera(context),
          CustomPaint(painter: AimPainter(_beam)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(30, 8, 30, 0),
            child: Txt(context.t('qr_b'), align: TextAlign.center, color: const Color(0xFFE9DAD0)),
          ),
          const Spacer(),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: MsgBox(dark: true)),
          if (widget.demo)
            TextButton(
              onPressed: () => context.act.scanned(qrFor('1000000001')),
              child: Txt.bold(context.t('qr_demo'), size: 14, color: const Color(0xFFFFB08A)),
            ),
          const SizedBox(height: 10),
          Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, math.max(MediaQuery.paddingOf(context).bottom, 8) + 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _round(context, Icons.qr_code_2_rounded, 'my_qr', () => context.act.openQr(mine: true)),
                _round(context, Icons.qr_code_scanner_rounded, 'scan_qr', null),
                _round(context, Icons.photo_outlined, 'upload_qr', () => pickQrPhoto(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Without [onTap] it is the one that is open now.
  static Widget _round(BuildContext context, IconData icon, String key, VoidCallback? onTap) {
    final on = onTap == null, size = on ? 76.0 : 60.0;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: InkResponse(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: C.white,
                  gradient: on ? const LinearGradient(colors: [Color(0xFFFF8A3D), Color(0xFFCF4A00)]) : null,
                  border: on ? Border.all(color: const Color(0x3DFF8A3D), width: 4) : null,
                ),
                child: Icon(icon, size: on ? 35 : 28, color: on ? C.white : C.orange),
              ),
              const SizedBox(height: 10),
              Txt.bold(context.t(key), size: 14, color: C.white, align: TextAlign.center, lines: 2),
            ],
          ),
        ),
      ),
    );
  }

  Widget _camera(BuildContext context) {
    final flow = context.act;
    return MobileScanner(
      onDetect: (found) {
        for (final b in found.barcodes) {
          if (flow.scanned(b.rawValue ?? '')) return;
        }
      },
      errorBuilder: (context, e) => ColoredBox(
        color: const Color(0xFF3A2C24),
        child: Align(
          alignment: const Alignment(0, -.12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 76),
            child: Txt(
              context.t(e.errorCode == MobileScannerErrorCode.permissionDenied ? 'cam_denied' : 'cam_error'),
              align: TextAlign.center,
              color: C.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark around a square hole, orange corners, and a line that moves up and down.
class AimPainter extends CustomPainter {
  AimPainter(this.beam) : super(repaint: beam);
  final Animation<double> beam;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width * .77, size.height * .37), r = side * .075;
    final box = Rect.fromCenter(center: Offset(size.width / 2, size.height * .44), width: side, height: side);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(RRect.fromRectAndRadius(box, Radius.circular(r))),
      Paint()..color = const Color(0xB817110E),
    );
    final long = side * .15, corner = Path();
    for (final (x, dx) in [(box.left, 1.0), (box.right, -1.0)]) {
      for (final (y, dy) in [(box.top, 1.0), (box.bottom, -1.0)]) {
        corner
          ..moveTo(x, y + dy * (r + long))
          ..lineTo(x, y + dy * r)
          ..quadraticBezierTo(x, y, x + dx * r, y)
          ..lineTo(x + dx * (r + long), y);
      }
    }
    canvas.drawPath(
      corner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFF8A3D),
    );
    final y = box.top + side * (.08 + .84 * Curves.easeInOut.transform(beam.value));
    final line = Rect.fromLTRB(box.left + side * .06, y - 1.5, box.right - side * .06, y + 1.5);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(line.inflate(5), const Radius.circular(6)),
        Paint()..color = const Color(0x40FF8A3D),
      )
      ..drawRRect(RRect.fromRectAndRadius(line, const Radius.circular(2)), Paint()..color = const Color(0xFFFF8A3D));
  }

  @override
  bool shouldRepaint(AimPainter oldDelegate) => false;
}

bool _choosing = false;

/// Opens the gallery of the phone and looks for a code in the photo. The photo stays on the phone.
Future<void> pickQrPhoto(BuildContext context) async {
  if (_choosing) return;
  _choosing = true;
  final flow = context.act;
  try {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2000,
      maxHeight: 2000,
      requestFullMetadata: false,
    );
    if (x == null) return;
    var codes = const <String>[];
    try {
      final found = await MobileScannerPlatform.instance.analyzeImage(x.path, formats: const [BarcodeFormat.qrCode]);
      codes = [for (final b in found?.barcodes ?? const <Barcode>[]) b.rawValue ?? ''];
    } on Object {
      // A picture that cannot be read counts as one without a code. The iPhone simulator always ends here.
    }
    await flow.showPhoto(x.path, codes);
  } on Exception {
    return; // the gallery did not open, or was closed by the phone
  } finally {
    _choosing = false;
  }
}

/// The photo that was chosen, and what its code says.
class QrPhotoScreen extends StatelessWidget {
  const QrPhotoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f, to = f.photoTo, path = f.photoPath, name = f.photoName ?? to ?? '';
    final ok = to != null, ink = ok ? const Color(0xFF135C32) : const Color(0xFF8C1D18);
    return Frame(
      title: context.t('photo_t'),
      sheet: true,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            height: MediaQuery.sizeOf(context).height * .44,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: const Color(0xFFE8D8CC), borderRadius: BorderRadius.circular(24)),
            child: path == null
                ? null
                : Image.file(
                    File(path),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.photo_outlined, size: 48, color: C.mute),
                  ),
          ),
          gap14,
          Semantics(
            liveRegion: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(color: ok ? C.greenBg : C.redBg, borderRadius: BorderRadius.circular(20)),
              child: Row(
                children: [
                  Icon(ok ? Icons.check_rounded : Icons.error_outline_rounded, size: 27, color: ink),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Txt(
                          ok ? context.t('photo_ok', {'name': name}) : context.t(f.photoBad),
                          size: 16,
                          w: FontWeight.w700,
                          color: ink,
                        ),
                        Txt(ok ? '${context.t('app')} · $to' : context.t('photo_none_b'), size: 14, color: ink),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      foot: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (ok) Btn(context.t('send_to', {'name': name}), context.act.usePhoto),
          Btn(context.t('photo_again'), () => pickQrPhoto(context), plain: true),
        ],
      ),
    );
  }
}

/// My own code, for others to scan.
class MyQrScreen extends StatelessWidget {
  const MyQrScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.f, number = f.myNumber;
    return Frame(
      title: context.t('my_qr'),
      body: number == null
          ? Box(
              pad: const EdgeInsets.all(24),
              child: Txt.mute(context.t('qr_none'), align: TextAlign.center),
            )
          : Column(
              children: [
                Box(
                  pad: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      children: [
                        const Brand(),
                        gap14,
                        Semantics(
                          image: true,
                          label: '${context.t('my_qr')}, $number',
                          child: CustomPaint(size: const Size.square(232), painter: QrPainter(qrCode(qrFor(number)))),
                        ),
                        gap14,
                        Txt.bold(f.myName ?? '', size: 18, align: TextAlign.center),
                        Txt(number, size: 17),
                      ],
                    ),
                  ),
                ),
                gap14,
                Txt.mute(context.t('my_qr_b'), align: TextAlign.center),
              ],
            ),
    );
  }
}

/// Dark squares on white. The box around it is white too, which is the quiet edge that readers need.
class QrPainter extends CustomPainter {
  QrPainter(this.rows);
  final List<List<bool>> rows;

  @override
  void paint(Canvas canvas, Size size) {
    final one = size.width / rows.length, ink = Paint()..color = C.ink;
    for (final (y, row) in rows.indexed) {
      for (final (x, on) in row.indexed) {
        // A hair wider, so that no light line shows between two squares.
        if (on) canvas.drawRect(Rect.fromLTWH(x * one, y * one, one + .4, one + .4), ink);
      }
    }
  }

  @override
  bool shouldRepaint(QrPainter oldDelegate) => oldDelegate.rows != rows;
}

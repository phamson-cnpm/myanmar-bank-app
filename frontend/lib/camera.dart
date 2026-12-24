import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:bank_core/bank_core.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'device.dart';
import 'parts.dart';

/// The picture as the core takes it. Android gives three planes that lie on their side by [sensor] degrees;
/// an iPhone gives one plane, upright already.
CameraFrame _frameOf(CameraImage x, int sensor) {
  final one = x.format.group == ImageFormatGroup.bgra8888;
  return CameraFrame(
    x.width,
    x.height,
    [for (final p in x.planes) (p.bytes, p.bytesPerRow, p.bytesPerPixel ?? (one ? 4 : 1))],
    turn: one ? 0 : sensor,
    bgra: one,
  );
}

/// On its own thread, so that the ring keeps moving.
Future<Uint8List> _jpeg(CameraFrame f) => Isolate.run(() => jpegOf(f));

/// Opens a camera, closes it when the app is left, and opens it again on return.
class CameraBox extends StatefulWidget {
  const CameraBox({super.key, required this.front, required this.quality, this.onLost, this.over});
  final bool front;
  final ResolutionPreset quality;

  /// The camera was closed in the middle of something.
  final VoidCallback? onLost;

  /// Drawn over the picture, but not over an error.
  final Widget? over;

  @override
  State<CameraBox> createState() => CameraBoxState();
}

class CameraBoxState extends State<CameraBox> with WidgetsBindingObserver {
  CameraController? _cam;
  String? _err;
  bool _opening = false, _gone = false;

  /// The newest picture out of the running camera.
  CameraImage? _image;

  /// The photo taken last. It covers the running camera until [live].
  Uint8List? _shot;

  bool get ready => _cam != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  @override
  void dispose() {
    _gone = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_close());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_cam == null) unawaited(_open());
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_cam != null) widget.onLost?.call();
      unawaited(_close());
    }
  }

  Future<void> _open() async {
    if (_opening || _gone) return;
    _opening = true;
    CameraController? c;
    try {
      final all = await availableCameras();
      final side = widget.front ? CameraLensDirection.front : CameraLensDirection.back;
      final one = all.where((c) => c.lensDirection == side).firstOrNull;
      if (one == null) throw CameraException('none', 'no camera on this side');
      c = CameraController(
        one,
        widget.quality,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.yuv420,
      );
      await c.initialize();
      // The app is upright only, so its pictures are too. An iPhone would turn both the preview and the photo as soon as
      // the phone is tilted, which happens easily above a card on a table.
      if (Platform.isIOS) await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (widget.front) {
        await c.setFlashMode(FlashMode.off).catchError((Object _) {});
      } else {
        await c.setFlashMode(FlashMode.auto).catchError((Object _) {});
      }
      if (_gone) {
        await c.dispose();
        return;
      }
      setState(() {
        _cam = c;
        _err = null;
      });
    } on CameraException catch (e) {
      await c?.dispose();
      if (!_gone) setState(() => _err = e.code.startsWith('CameraAccess') ? 'cam_denied' : 'cam_error');
    } on Exception {
      if (!_gone) setState(() => _err = 'cam_error');
    } finally {
      _opening = false;
    }
  }

  Future<void> _close() async {
    final c = _cam;
    _cam = null;
    _image = null;
    if (!_gone && mounted) setState(() {});
    try {
      if (c != null && c.value.isStreamingImages) await c.stopImageStream();
      await c?.dispose();
    } on CameraException {
      return;
    }
  }

  /// A JPEG straight from the camera. The file on the phone is deleted at once. The picture on the screen stands still
  /// from here on, and it is this photo, not just the last one of the preview: people see what is being sent.
  Future<Uint8List?> photo() async {
    try {
      final x = await _cam?.takePicture();
      if (x == null) return null;
      final b = await File(x.path).readAsBytes();
      await deleteQuietly(x.path);
      if (mounted) setState(() => _shot = b);
      return b;
    } on Exception {
      return null;
    }
  }

  /// Back to the running camera, for the next photo.
  void live() {
    if (mounted && _shot != null) setState(() => _shot = null);
  }

  /// A picture out of the running camera, upright and not mirrored, as a JPEG. Unlike [photo] it makes no sound on an
  /// iPhone and does not hold up the preview, so the face scan can ask for one several times a second.
  Future<Uint8List?> frame() async {
    final c = _cam;
    if (c == null) return null;
    try {
      _image = null; // not one from before the last question
      if (!c.value.isStreamingImages) await c.startImageStream((x) => _image = x);
      for (var i = 0; i < 40 && _image == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      final x = _image;
      if (x == null || c != _cam) return null;
      return await _jpeg(_frameOf(x, c.description.sensorOrientation));
    } on Object catch (e, s) {
      if (c == _cam) FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'camera'));
      return null;
    }
  }

  /// The scan is over: no more pictures are needed.
  Future<void> rest() async {
    final c = _cam;
    _image = null;
    try {
      if (c != null && c.value.isStreamingImages) await c.stopImageStream();
    } on CameraException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _cam;
    if (_err != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Txt(context.t(_err!), align: TextAlign.center),
              Btn(context.t('try_again'), _open, plain: true),
            ],
          ),
        ),
      );
    }
    if (c == null) return _under(const Center(child: CircularProgressIndicator(color: C.soft)));
    Widget view = CameraPreview(c);
    // The patched iPhone camera does not mirror. People expect a mirror, so only the picture on screen is turned.
    if (widget.front && Platform.isIOS) view = Transform.flip(flipX: true, child: view);
    final s = c.value.previewSize; // landscape numbers
    return _under(
      ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(width: s?.height ?? 720, height: s?.width ?? 1280, child: view),
        ),
      ),
    );
  }

  Widget _under(Widget view) => Stack(
    fit: StackFit.expand,
    children: [
      view,
      // Cut to the frame in the same way as the preview, so nothing jumps. Until it is decoded, the preview shows.
      if (_shot != null) Image.memory(_shot!, fit: BoxFit.cover, cacheWidth: 1080, gaplessPlayback: true),
      ?widget.over,
    ],
  );
}

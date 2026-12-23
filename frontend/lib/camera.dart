import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'device.dart';
import 'parts.dart';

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
      c = CameraController(one, widget.quality, enableAudio: false);
      await c.initialize();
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
    if (!_gone && mounted) setState(() {});
    try {
      await c?.dispose();
    } on CameraException {
      return;
    }
  }

  /// A JPEG straight from the camera. The file on the phone is deleted at once.
  Future<Uint8List?> photo() async {
    try {
      final x = await _cam?.takePicture();
      if (x == null) return null;
      final b = await File(x.path).readAsBytes();
      await deleteQuietly(x.path);
      return b;
    } on Exception {
      return null;
    }
  }

  Future<bool> record() async {
    try {
      if (_cam == null) return false;
      await _cam!.startVideoRecording();
      return true;
    } on Exception {
      return false;
    }
  }

  /// The path of the mp4 in the temporary folder of the app.
  Future<String?> stop() async {
    try {
      return (await _cam?.stopVideoRecording())?.path;
    } on Exception {
      return null;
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

  Widget _under(Widget view) =>
      widget.over == null ? view : Stack(fit: StackFit.expand, children: [view, widget.over!]);
}

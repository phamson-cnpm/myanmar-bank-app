import 'dart:math' as math;
import 'dart:typed_data';

/// One picture out of the running camera, as Android (three planes) or iPhone (one plane) gives it.
class CameraFrame {
  const CameraFrame(
    this.width,
    this.height,
    this.planes, {
    this.turn = 0,
    this.bgra = false,
  });
  final int width, height;

  /// The bytes of each plane, how far one row is from the next, and one pixel from the next.
  final List<(Uint8List, int, int)> planes;

  /// Degrees to turn it to the right, so that the head is up.
  final int turn;

  /// iPhone: blue, green, red and an unused byte for each pixel. Otherwise Y, Cb and Cr.
  final bool bgra;
}

/// Turns a camera picture into an upright JPEG. It is never mirrored: the server tells left from right.
///
/// `takePicture` would do as well, but it clicks each time on an iPhone, and the face scan needs up to three pictures
/// a second.
Uint8List jpegOf(CameraFrame f, {int quality = 82}) {
  final w = f.width & ~1, h = f.height & ~1, cw = w >> 1, ch = h >> 1;
  final side = f.turn % 180 != 0, ow = side ? h : w, oh = side ? w : h;
  final Uint8List y, cb, cr;
  if (f.bgra) {
    final (bytes, row, step) = f.planes.first;
    final p = _fromBgra(bytes, row, step, w, h);
    y = _turned(p.$1, w, 1, w, h, f.turn);
    cb = _turned(p.$2, cw, 1, cw, ch, f.turn);
    cr = _turned(p.$3, cw, 1, cw, ch, f.turn);
  } else {
    final [a, b, c] = f.planes;
    y = _turned(a.$1, a.$2, a.$3, w, h, f.turn);
    cb = _turned(b.$1, b.$2, b.$3, cw, ch, f.turn);
    cr = _turned(c.$1, c.$2, c.$3, cw, ch, f.turn);
  }
  return _Jpeg(quality).encode(y, cb, cr, ow, oh);
}

/// Copies one plane without its padding, turned to the right by [turn] degrees.
Uint8List _turned(Uint8List s, int row, int step, int w, int h, int turn) {
  final out = Uint8List(w * h);
  // Where the first pixel comes from, and how far the source moves for one pixel right and one row down.
  final (int from, int dx, int dy, int ow, int oh) = switch (turn % 360) {
    90 => ((h - 1) * row, -row, step, h, w),
    180 => ((h - 1) * row + (w - 1) * step, -step, -row, w, h),
    270 => ((w - 1) * step, row, -step, h, w),
    _ => (0, step, row, w, h),
  };
  var o = 0;
  for (var y = 0; y < oh; y++) {
    var i = from + y * dy;
    for (var x = 0; x < ow; x++) {
      out[o++] = s[i];
      i += dx;
    }
  }
  return out;
}

(Uint8List, Uint8List, Uint8List) _fromBgra(
  Uint8List s,
  int row,
  int step,
  int w,
  int h,
) {
  final y = Uint8List(w * h);
  final cb = Uint8List(w * h >> 2), cr = Uint8List(w * h >> 2);
  var c = 0;
  for (var j = 0; j < h; j += 2) {
    for (var i = 0; i < w; i += 2) {
      var r = 0, g = 0, b = 0;
      for (var k = 0; k < 4; k++) {
        final x = i + (k & 1), v = j + (k >> 1), p = v * row + x * step;
        final pb = s[p], pg = s[p + 1], pr = s[p + 2];
        y[v * w + x] = (19595 * pr + 38470 * pg + 7471 * pb + 32768) >> 16;
        r += pr;
        g += pg;
        b += pb;
      }
      // The half of a step is left out at the top, so that nothing runs over 255.
      cb[c] = ((-11059 * r - 21709 * g + 32768 * b + 131072) >> 18) + 128 & 255;
      cr[c] = ((32768 * r - 27439 * g - 5329 * b + 131072) >> 18) + 128 & 255;
      if (b == 1020 && r == 0 && g == 0) cb[c] = 255;
      if (r == 1020 && g == 0 && b == 0) cr[c] = 255;
      c++;
    }
  }
  return (y, cb, cr);
}

/// A plain baseline JPEG: 4:2:0, with the tables from the standard.
class _Jpeg {
  _Jpeg(int quality) {
    final q = quality.clamp(1, 100), k = q < 50 ? 5000 ~/ q : 200 - q * 2;
    for (var i = 0; i < 64; i++) {
      _qy[i] = ((_lum[i] * k + 50) ~/ 100).clamp(1, 255);
      _qc[i] = ((_chr[i] * k + 50) ~/ 100).clamp(1, 255);
      // The fast transform below leaves each value too large by these factors.
      final f = _aan[i >> 3] * _aan[i & 7] * 8;
      _fy[i] = 1 / (_qy[i] * f);
      _fc[i] = 1 / (_qc[i] * f);
    }
  }

  final _qy = Uint8List(64), _qc = Uint8List(64);
  final _fy = Float64List(64), _fc = Float64List(64);
  final _b = Float64List(64);
  final _z = Int32List(64);

  Uint8List _out = Uint8List(1 << 17);
  int _n = 0, _bits = 0, _have = 0;

  void _byte(int v) {
    if (_n == _out.length)
      _out = Uint8List(_out.length * 2)..setRange(0, _n, _out);
    _out[_n++] = v;
  }

  void _word(int v) {
    _byte(v >> 8);
    _byte(v & 255);
  }

  void _put(int code, int length) {
    _bits = _bits << length | code;
    _have += length;
    while (_have >= 8) {
      final v = _bits >> _have - 8 & 255;
      _byte(v);
      if (v == 255) _byte(0);
      _have -= 8;
    }
    _bits &= (1 << _have) - 1;
  }

  Uint8List encode(Uint8List y, Uint8List cb, Uint8List cr, int w, int h) {
    _word(0xFFD8);
    _word(0xFFE0);
    _word(16);
    for (final v in const [
      0x4A,
      0x46,
      0x49,
      0x46,
      0,
      1,
      1,
      0,
      0,
      1,
      0,
      1,
      0,
      0,
    ])
      _byte(v);
    for (final (i, q) in [_qy, _qc].indexed) {
      _word(0xFFDB);
      _word(67);
      _byte(i);
      for (var k = 0; k < 64; k++) {
        _byte(q[_zig[k]]);
      }
    }
    _word(0xFFC0);
    _word(17);
    _byte(8);
    _word(h);
    _word(w);
    for (final v in const [3, 1, 0x22, 0, 2, 0x11, 1, 3, 0x11, 1]) {
      _byte(v);
    }
    for (final (id, t) in [
      (0x00, _dcY),
      (0x10, _acY),
      (0x01, _dcC),
      (0x11, _acC),
    ]) {
      _word(0xFFC4);
      _word(19 + t.values.length);
      _byte(id);
      t.counts.forEach(_byte);
      t.values.forEach(_byte);
    }
    _word(0xFFDA);
    _word(12);
    for (final v in const [3, 1, 0x00, 2, 0x11, 3, 0x11, 0, 63, 0]) {
      _byte(v);
    }
    final cw = w >> 1, ch = h >> 1;
    var dy = 0, du = 0, dv = 0;
    for (var j = 0; j < h; j += 16) {
      for (var i = 0; i < w; i += 16) {
        dy = _block(y, w, h, i, j, _fy, dy, _dcY, _acY);
        dy = _block(y, w, h, i + 8, j, _fy, dy, _dcY, _acY);
        dy = _block(y, w, h, i, j + 8, _fy, dy, _dcY, _acY);
        dy = _block(y, w, h, i + 8, j + 8, _fy, dy, _dcY, _acY);
        du = _block(cb, cw, ch, i >> 1, j >> 1, _fc, du, _dcC, _acC);
        dv = _block(cr, cw, ch, i >> 1, j >> 1, _fc, dv, _dcC, _acC);
      }
    }
    if (_have > 0) _put((1 << 8 - _have) - 1, 8 - _have);
    _word(0xFFD9);
    return Uint8List.sublistView(_out, 0, _n);
  }

  int _block(
    Uint8List s,
    int w,
    int h,
    int x,
    int y,
    Float64List f,
    int last,
    _Codes dc,
    _Codes ac,
  ) {
    final b = _b;
    var k = 0;
    for (var j = 0; j < 8; j++) {
      // Past the edge the last row and column go on.
      final v = y + j, row = (v < h ? v : h - 1) * w;
      for (var i = 0; i < 8; i++) {
        final u = x + i;
        b[k++] = s[row + (u < w ? u : w - 1)] - 128.0;
      }
    }
    for (var i = 0; i < 64; i += 8) {
      _dct(b, i, 1);
    }
    for (var i = 0; i < 8; i++) {
      _dct(b, i, 8);
    }
    final z = _z;
    var end = 0;
    for (var i = 0; i < 64; i++) {
      final at = _zig[i], q = (b[at] * f[at]).round();
      z[i] = q;
      if (q != 0) end = i;
    }
    _value(z[0] - last, 0, dc);
    var run = 0;
    for (var i = 1; i <= end; i++) {
      if (z[i] == 0) {
        run++;
        continue;
      }
      while (run > 15) {
        _put(ac.code[0xF0], ac.size[0xF0]);
        run -= 16;
      }
      _value(z[i], run, ac);
      run = 0;
    }
    if (end < 63) _put(ac.code[0], ac.size[0]);
    return z[0];
  }

  void _value(int v, int run, _Codes t) {
    final n = v.abs().bitLength, id = run << 4 | n;
    _put(t.code[id], t.size[id]);
    if (n > 0) _put(v < 0 ? v + (1 << n) - 1 : v, n);
  }

  /// Eight values, [d] apart, after Arai, Agui and Nakajima.
  static void _dct(Float64List b, int o, int d) {
    final a0 = b[o], a1 = b[o + d], a2 = b[o + 2 * d], a3 = b[o + 3 * d];
    final a4 = b[o + 4 * d], a5 = b[o + 5 * d], a6 = b[o + 6 * d];
    final a7 = b[o + 7 * d];
    final s0 = a0 + a7, s1 = a1 + a6, s2 = a2 + a5, s3 = a3 + a4;
    final t4 = a3 - a4, t5 = a2 - a5, t6 = a1 - a6, t7 = a0 - a7;
    final e0 = s0 + s3, e3 = s0 - s3, e1 = s1 + s2, e2 = s1 - s2;
    b[o] = e0 + e1;
    b[o + 4 * d] = e0 - e1;
    final z1 = (e2 + e3) * .7071067811865476;
    b[o + 2 * d] = e3 + z1;
    b[o + 6 * d] = e3 - z1;
    final f0 = t4 + t5, f1 = t5 + t6, f2 = t6 + t7;
    final z5 = (f0 - f2) * .38268343236508984;
    final z2 = .541196100146197 * f0 + z5;
    final z4 = 1.3065629648763766 * f2 + z5;
    final z3 = f1 * .7071067811865476;
    final g0 = t7 + z3, g1 = t7 - z3;
    b[o + 5 * d] = g1 + z2;
    b[o + 3 * d] = g1 - z2;
    b[o + d] = g0 + z4;
    b[o + 7 * d] = g0 - z4;
  }

  static final _aan = [
    1.0,
    for (var k = 1; k < 8; k++) math.cos(k * math.pi / 16) * math.sqrt2,
  ];
}

/// The code of each value, from how many codes there are of each length.
class _Codes {
  _Codes(this.counts, this.values) {
    var c = 0, k = 0;
    for (final (i, n) in counts.indexed) {
      for (var j = 0; j < n; j++) {
        code[values[k]] = c++;
        size[values[k++]] = i + 1;
      }
      c <<= 1;
    }
  }
  final List<int> counts, values;
  final code = Uint16List(256), size = Uint8List(256);
}

const _zig = [
  0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, //
  12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
  35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
  58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
];
const _lum = [
  16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, //
  14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
  18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
  49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99,
];
final _chr = [
  17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99, //
  24, 26, 56, 99, 99, 99, 99, 99, 47, 66, ...List.filled(38, 99),
];

final _dcY = _Codes(
  const [0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0],
  const [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
);
final _dcC = _Codes(
  const [0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0],
  const [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
);
final _acY = _Codes(
  const [0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 0x7d],
  const [
    0x01, 0x02, 0x03, 0x00, 0x04, 0x11, 0x05, 0x12, 0x21, 0x31, 0x41, 0x06, //
    0x13, 0x51, 0x61, 0x07, 0x22, 0x71, 0x14, 0x32, 0x81, 0x91, 0xa1, 0x08,
    0x23, 0x42, 0xb1, 0xc1, 0x15, 0x52, 0xd1, 0xf0, 0x24, 0x33, 0x62, 0x72,
    0x82, 0x09, 0x0a, 0x16, 0x17, 0x18, 0x19, 0x1a, 0x25, 0x26, 0x27, 0x28,
    0x29, 0x2a, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3a, 0x43, 0x44, 0x45,
    0x46, 0x47, 0x48, 0x49, 0x4a, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58, 0x59,
    0x5a, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x73, 0x74, 0x75,
    0x76, 0x77, 0x78, 0x79, 0x7a, 0x83, 0x84, 0x85, 0x86, 0x87, 0x88, 0x89,
    0x8a, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9a, 0xa2, 0xa3,
    0xa4, 0xa5, 0xa6, 0xa7, 0xa8, 0xa9, 0xaa, 0xb2, 0xb3, 0xb4, 0xb5, 0xb6,
    0xb7, 0xb8, 0xb9, 0xba, 0xc2, 0xc3, 0xc4, 0xc5, 0xc6, 0xc7, 0xc8, 0xc9,
    0xca, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8, 0xd9, 0xda, 0xe1, 0xe2,
    0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9, 0xea, 0xf1, 0xf2, 0xf3, 0xf4,
    0xf5, 0xf6, 0xf7, 0xf8, 0xf9, 0xfa,
  ],
);
final _acC = _Codes(
  const [0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 0x77],
  const [
    0x00, 0x01, 0x02, 0x03, 0x11, 0x04, 0x05, 0x21, 0x31, 0x06, 0x12, 0x41, //
    0x51, 0x07, 0x61, 0x71, 0x13, 0x22, 0x32, 0x81, 0x08, 0x14, 0x42, 0x91,
    0xa1, 0xb1, 0xc1, 0x09, 0x23, 0x33, 0x52, 0xf0, 0x15, 0x62, 0x72, 0xd1,
    0x0a, 0x16, 0x24, 0x34, 0xe1, 0x25, 0xf1, 0x17, 0x18, 0x19, 0x1a, 0x26,
    0x27, 0x28, 0x29, 0x2a, 0x35, 0x36, 0x37, 0x38, 0x39, 0x3a, 0x43, 0x44,
    0x45, 0x46, 0x47, 0x48, 0x49, 0x4a, 0x53, 0x54, 0x55, 0x56, 0x57, 0x58,
    0x59, 0x5a, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x73, 0x74,
    0x75, 0x76, 0x77, 0x78, 0x79, 0x7a, 0x82, 0x83, 0x84, 0x85, 0x86, 0x87,
    0x88, 0x89, 0x8a, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0x98, 0x99, 0x9a,
    0xa2, 0xa3, 0xa4, 0xa5, 0xa6, 0xa7, 0xa8, 0xa9, 0xaa, 0xb2, 0xb3, 0xb4,
    0xb5, 0xb6, 0xb7, 0xb8, 0xb9, 0xba, 0xc2, 0xc3, 0xc4, 0xc5, 0xc6, 0xc7,
    0xc8, 0xc9, 0xca, 0xd2, 0xd3, 0xd4, 0xd5, 0xd6, 0xd7, 0xd8, 0xd9, 0xda,
    0xe2, 0xe3, 0xe4, 0xe5, 0xe6, 0xe7, 0xe8, 0xe9, 0xea, 0xf2, 0xf3, 0xf4,
    0xf5, 0xf6, 0xf7, 0xf8, 0xf9, 0xfa,
  ],
);

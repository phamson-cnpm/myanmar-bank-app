/// A small QR writer: bytes, error correction M, versions 1 to 6. Enough for a payment code of 100 letters.
library;

import 'dart:convert';

/// What "My QR" holds. Only the number: the name on the confirmation always comes from the bank, never from a code.
String qrFor(String account) => 'demobank://pay?to=$account';

/// The account number in one of our codes, or null for anything else.
String? accountInQr(String raw) =>
    RegExp(r'^demobank://pay\?to=(\d{6,20})$').firstMatch(raw.trim())?[1];

/// Rows of dark (true) and light modules, without the quiet edge.
List<List<bool>> qrCode(String text) {
  final data = utf8.encode(text);
  // Data words, blocks, error words in each block: level M of ISO 18004.
  const table = [
    (16, 1, 10),
    (28, 1, 16),
    (44, 1, 26),
    (64, 2, 18),
    (86, 2, 24),
    (108, 4, 16),
  ];
  final v = 1 + table.indexWhere((t) => data.length + 2 <= t.$1);
  if (v == 0) throw ArgumentError('too long for a QR code');
  final (words, blocks, ecc) = table[v - 1];
  final n = 17 + 4 * v;

  // The bits: mode, length, bytes, end, padding.
  final bits = <int>[];
  void put(int value, int len) {
    for (var i = len - 1; i >= 0; i--) {
      bits.add(value >> i & 1);
    }
  }

  put(4, 4);
  put(data.length, 8);
  for (final b in data) {
    put(b, 8);
  }
  put(0, (words * 8 - bits.length).clamp(0, 4));
  while (bits.length % 8 != 0) {
    bits.add(0);
  }
  final all = [
    for (var i = 0; i < bits.length; i += 8)
      [for (var j = 0; j < 8; j++) bits[i + j]].fold(0, (a, b) => a << 1 | b),
  ];
  for (var pad = 0xEC; all.length < words; pad ^= 0xEC ^ 0x11) {
    all.add(pad);
  }

  // Blocks of equal length in these versions, each with its own error words, then woven together.
  final size = words ~/ blocks, gen = _generator(ecc);
  final parts = [
    for (var b = 0; b < blocks; b++) all.sublist(b * size, (b + 1) * size),
  ];
  final errs = [for (final p in parts) _remainder(p, gen)];
  final out = [
    for (var i = 0; i < size; i++)
      for (final p in parts) p[i],
    for (var i = 0; i < ecc; i++)
      for (final e in errs) e[i],
  ];

  final dark = List.generate(n, (_) => List.filled(n, false)),
      fixed = List.generate(n, (_) => List.filled(n, false));
  void set(int r, int c, bool on) {
    if (r < 0 || c < 0 || r >= n || c >= n) return;
    dark[r][c] = on;
    fixed[r][c] = true;
  }

  for (final (r0, c0) in [(3, 3), (3, n - 4), (n - 4, 3)]) {
    for (var r = -4; r <= 4; r++) {
      for (var c = -4; c <= 4; c++) {
        final d = r.abs() > c.abs() ? r.abs() : c.abs();
        set(r0 + r, c0 + c, d != 2 && d != 4);
      }
    }
  }
  if (v > 1) {
    for (var r = -2; r <= 2; r++) {
      for (var c = -2; c <= 2; c++) {
        final d = r.abs() > c.abs() ? r.abs() : c.abs();
        set(n - 7 + r, n - 7 + c, d != 1);
      }
    }
  }
  for (var i = 8; i < n - 8; i++) {
    set(6, i, i.isEven);
    set(i, 6, i.isEven);
  }
  void format(int mask) {
    var rem = mask; // level M is 00
    for (var i = 0; i < 10; i++) {
      rem = rem << 1 ^ (rem >> 9) * 0x537;
    }
    final f = (mask << 10 | rem) ^ 0x5412;
    bool bit(int i) => f >> i & 1 == 1;
    for (var i = 0; i < 6; i++) {
      set(i, 8, bit(i));
    }
    set(7, 8, bit(6));
    set(8, 8, bit(7));
    set(8, 7, bit(8));
    for (var i = 9; i < 15; i++) {
      set(8, 14 - i, bit(i));
    }
    for (var i = 0; i < 8; i++) {
      set(8, n - 1 - i, bit(i));
    }
    for (var i = 8; i < 15; i++) {
      set(n - 15 + i, 8, bit(i));
    }
    set(n - 8, 8, true);
  }

  format(0); // keeps the places
  var k = 0;
  for (var right = n - 1; right > 0; right -= 2) {
    if (right == 6) right = 5;
    final up = (right + 1) & 2 == 0;
    for (var i = 0; i < n; i++) {
      final r = up ? n - 1 - i : i;
      for (final c in [right, right - 1]) {
        if (fixed[r][c]) continue;
        dark[r][c] =
            k < out.length * 8 && out[k >> 3] >> (7 - (k & 7)) & 1 == 1;
        k++;
      }
    }
  }

  bool flips(int m, int r, int c) => switch (m) {
    0 => (r + c).isEven,
    1 => r.isEven,
    2 => c % 3 == 0,
    3 => (r + c) % 3 == 0,
    4 => (r ~/ 2 + c ~/ 3).isEven,
    5 => r * c % 2 + r * c % 3 == 0,
    6 => (r * c % 2 + r * c % 3).isEven,
    _ => ((r + c) % 2 + r * c % 3).isEven,
  };
  void mask(int m) {
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (!fixed[r][c] && flips(m, r, c)) dark[r][c] = !dark[r][c];
      }
    }
  }

  var best = 0, least = 1 << 30;
  for (var m = 0; m < 8; m++) {
    mask(m);
    format(m);
    final p = _penalty(dark);
    if (p < least) (best, least) = (m, p);
    mask(m); // off again
  }
  mask(best);
  format(best);
  return dark;
}

int _mul(int a, int b) {
  var z = 0;
  for (var i = 7; i >= 0; i--) {
    z = z << 1 ^ (z >> 7) * 0x11D;
    z ^= (b >> i & 1) * a;
  }
  return z;
}

List<int> _generator(int degree) {
  final g = List.filled(degree, 0)..[degree - 1] = 1;
  var root = 1;
  for (var i = 0; i < degree; i++) {
    for (var j = 0; j < degree; j++) {
      g[j] = _mul(g[j], root) ^ (j + 1 < degree ? g[j + 1] : 0);
    }
    root = _mul(root, 2);
  }
  return g;
}

List<int> _remainder(List<int> data, List<int> gen) {
  var r = List.filled(gen.length, 0);
  for (final b in data) {
    final f = b ^ r.first;
    r = [...r.skip(1), 0];
    for (var i = 0; i < gen.length; i++) {
      r[i] ^= _mul(gen[i], f);
    }
  }
  return r;
}

int _penalty(List<List<bool>> d) {
  final n = d.length;
  var p = 0, on = 0;
  for (var turn = 0; turn < 2; turn++) {
    bool at(int a, int b) => turn == 0 ? d[a][b] : d[b][a];
    for (var a = 0; a < n; a++) {
      var run = 0;
      for (var b = 0; b < n; b++) {
        run = b > 0 && at(a, b) == at(a, b - 1) ? run + 1 : 1;
        if (run == 5) p += 3;
        if (run > 5) p++;
        if (b + 11 <= n) {
          const look = [true, false, true, true, true, false, true];
          bool like(int from) => [
            for (var i = 0; i < 7; i++) at(a, b + from + i) == look[i],
          ].every((x) => x);
          bool light(int from) => [
            for (var i = 0; i < 4; i++) !at(a, b + from + i),
          ].every((x) => x);
          if (like(0) && light(7) || light(0) && like(4)) p += 40;
        }
      }
    }
  }
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      if (d[r][c]) on++;
      if (r > 0 &&
          c > 0 &&
          d[r][c] == d[r - 1][c] &&
          d[r][c] == d[r][c - 1] &&
          d[r][c] == d[r - 1][c - 1])
        p += 3;
    }
  }
  return p + (on * 20 - n * n * 10).abs() ~/ (n * n) * 10;
}

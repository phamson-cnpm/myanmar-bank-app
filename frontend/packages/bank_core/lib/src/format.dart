/// Myanmar time is UTC+6:30, with no daylight saving.
const myanmarOffset = Duration(hours: 6, minutes: 30);

String money(int n) {
  final s = n.abs().toString(), b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// Digits typed by a person, with Myanmar digits turned into 0-9.
String digits(String s) {
  final b = StringBuffer();
  for (final c in s.runes) {
    if (c >= 0x30 && c <= 0x39) b.writeCharCode(c);
    if (c >= 0x1040 && c <= 0x1049) b.writeCharCode(c - 0x1040 + 0x30);
  }
  return b.toString();
}

/// `+959...` for a Myanmar mobile number, or null.
String? normalizePhone(String raw) {
  var d = digits(raw);
  if (d.startsWith('959')) {
    d = d.substring(3);
  } else if (d.startsWith('09')) {
    d = d.substring(2);
  } else {
    return null;
  }
  return d.length >= 7 && d.length <= 9 ? '+959$d' : null;
}

String prettyPhone(String p) {
  final n = normalizePhone(p);
  if (n == null) return p;
  final r = n.substring(4);
  return '+95 9 ${r.substring(0, 3)} ${r.substring(3, r.length - 3)} ${r.substring(r.length - 3)}';
}

String maskPhone(String p) {
  final n = normalizePhone(p);
  if (n == null) return p;
  final r = n.substring(4);
  return '+95 9 ${r.substring(0, 2)}••• •${r.substring(r.length - 3)}';
}

/// Keeps the region part and the last three characters.
String maskNrc(String s) {
  final i = s.lastIndexOf(')');
  if (i < 0 || s.length - i < 5) return '•••';
  return '${s.substring(0, i + 1)}•••${s.substring(s.length - 3)}';
}

String two(int n) => n.toString().padLeft(2, '0');

/// `1990-05-03` to `03/05/1990`. [hidden] keeps only the year.
String prettyDob(String iso, {bool hidden = false}) {
  final p = iso.split('-');
  if (p.length != 3) return iso;
  return hidden ? '••/••/${p[0]}' : '${p[2]}/${p[1]}/${p[0]}';
}

String isoDay(DateTime utc) {
  final t = utc.toUtc().add(myanmarOffset);
  return '${t.year}-${two(t.month)}-${two(t.day)}';
}

String clock(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  return '${s ~/ 60}:${two(s % 60)}';
}

/// `21/12/2026 16:50`, in Myanmar time.
String whenText(DateTime t) {
  final m = t.toUtc().add(myanmarOffset);
  return '${two(m.day)}/${two(m.month)}/${m.year} ${two(m.hour)}:${two(m.minute)}';
}

/// How long an account number is.
const accountDigits = 10;

/// `9500 1000 2000 3001`
String prettyCard(String d) =>
    d.replaceAllMapped(RegExp(r'\d{4}(?=\d)'), (m) => '${m[0]} ');

/// `09 770 000 001`, also while it is being typed.
String prettyTyped(String d) {
  final p = <String>[];
  for (var i = d.startsWith('95') ? 3 : 2, from = 0; from < d.length; i += 3) {
    p.add(d.substring(from, i < d.length ? i : d.length));
    from = i;
  }
  return p.join(' ');
}

/// An account number in a pasted message, and the amount beside it (0 when there is none).
({String number, int amount})? readMessage(String raw) {
  // Myanmar digits become 0-9, and everything else stays where it is.
  final s = String.fromCharCodes([
    for (final c in raw.runes)
      c >= 0x1040 && c <= 0x1049 ? c - 0x1040 + 0x30 : c,
  ]).toLowerCase();
  final account = RegExp(
    '(?<![\\d,.])(?:\\d[ -]?){${accountDigits - 1}}\\d(?![\\d]|[,.]\\d)',
  ).allMatches(s).where((m) => !digits(m[0]!).startsWith('0')).firstOrNull;
  if (account == null) return null;
  final rest = s.replaceRange(account.start, account.end, ' ; ');
  var best = 0, sure = false;
  for (final m in RegExp(
    r'(?<![\d+])(\d{1,3}(?:[,. ]\d{3})+|\d+(?:\.\d+)?)\s*(k\b|lakhs?\b|သိန်း)?\s*(mmk|kyats?|ks\b|ကျပ်)?',
  ).allMatches(rest)) {
    final n = m[1]!, grouped = RegExp(r'^\d{1,3}([,. ]\d{3})+$').hasMatch(n);
    final times = m[2] == null ? 1 : (m[2] == 'k' ? 1000 : 100000);
    final v = grouped && times == 1
        ? int.parse(digits(n))
        : ((double.tryParse(n) ?? 0) * times).round();
    // A phone number, a day or a time is no amount.
    if (v < 100 || v > 999999999 || n.startsWith('0')) continue;
    final marked = grouped || m[2] != null || m[3] != null;
    if (marked && !sure || marked == sure && v > best) best = v;
    sure |= marked;
  }
  return (number: digits(account[0]!), amount: best);
}

/// `Six hundred fifty thousand kyat`, or `6 သိန်း 5 သောင်း ကျပ်`, so that a zero too many is seen.
String amountWords(String lang, int n) {
  if (n <= 0) return '';
  if (lang == 'my') {
    final p = <String>[];
    var left = n;
    for (final (unit, name) in const [
      (100000, 'သိန်း'),
      (10000, 'သောင်း'),
      (1000, 'ထောင်'),
      (100, 'ရာ'),
    ]) {
      if (left >= unit) p.add('${money(left ~/ unit)} $name');
      left %= unit;
    }
    if (left > 0) p.add('$left');
    return '${p.join(' ')} ကျပ်';
  }
  const ones = [
    '',
    'one',
    'two',
    'three',
    'four',
    'five',
    'six',
    'seven',
    'eight',
    'nine',
    'ten',
    'eleven',
    'twelve', //
    'thirteen',
    'fourteen',
    'fifteen',
    'sixteen',
    'seventeen',
    'eighteen',
    'nineteen',
  ];
  const tens = [
    '',
    '',
    'twenty',
    'thirty',
    'forty',
    'fifty',
    'sixty',
    'seventy',
    'eighty',
    'ninety',
  ];
  String small(int x) => [
    if (x > 99) '${ones[x ~/ 100]} hundred',
    if (x % 100 > 0 && x % 100 < 20) ones[x % 100],
    if (x % 100 > 19)
      '${tens[x % 100 ~/ 10]}${x % 10 > 0 ? '-${ones[x % 10]}' : ''}',
  ].join(' ');
  final p = <String>[];
  for (final (unit, name) in const [
    (1000000000, ' billion'),
    (1000000, ' million'),
    (1000, ' thousand'),
    (1, ''),
  ]) {
    final x = n ~/ unit % 1000;
    if (x > 0) p.add('${small(x)}$name');
  }
  final s = p.join(' ');
  return '${s[0].toUpperCase()}${s.substring(1)} kyat';
}

/// `21 Dec`, with the year when it is not this one. Null for today: that word is in the strings.
String? dayText(String lang, DateTime t, DateTime now) {
  if (isoDay(t) == isoDay(now)) return null;
  const en = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  const my = [
    'ဇန်နဝါရီ', 'ဖေဖော်ဝါရီ', 'မတ်', 'ဧပြီ', 'မေ', 'ဇွန်', //
    'ဇူလိုင်', 'ဩဂုတ်', 'စက်တင်ဘာ', 'အောက်တိုဘာ', 'နိုဝင်ဘာ', 'ဒီဇင်ဘာ',
  ];
  final m = t.toUtc().add(myanmarOffset),
      y = now.toUtc().add(myanmarOffset).year;
  final name = (lang == 'my' ? my : en)[m.month - 1];
  return '${m.day} $name${m.year == y ? '' : ' ${m.year}'}';
}

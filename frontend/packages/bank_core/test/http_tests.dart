// Run with: dart run test/http_tests.dart
// The same app over real HTTP: a local server reads the bytes and passes them to the MockServer.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bank_core/bank_core.dart';
import 'package:bank_core/io.dart';

class NoBio implements Biometrics {
  @override
  Future<bool> available() async => false;
  @override
  Future<bool> authenticate(String reason) async => false;
}

/// A plain multipart reader, written on its own so that it does not share mistakes with the sender.
({Map<String, String> fields, List<FilePart> files}) parse(
  Uint8List b,
  String type,
) {
  final edge = '--${RegExp('boundary=(.+)').firstMatch(type)![1]!}';
  final s = latin1.decode(b), fields = <String, String>{}, files = <FilePart>[];
  final parts = s.split(edge);
  if (parts.first.isNotEmpty || parts.last != '--\r\n')
    throw 'than multipart sai o dau hoac cuoi';
  for (final p in parts.sublist(1, parts.length - 1)) {
    if (!p.startsWith('\r\n') || !p.endsWith('\r\n')) throw 'thieu xuong dong';
    final cut = p.indexOf('\r\n\r\n'),
        head = p.substring(2, cut),
        body = p.substring(cut + 4, p.length - 2);
    final name = RegExp(r'name="([^"]*)"').firstMatch(head)![1]!,
        file = RegExp(r'filename="([^"]*)"').firstMatch(head)?[1];
    if (file == null) {
      fields[name] = utf8.decode(latin1.encode(body));
    } else {
      files.add(
        FilePart(
          name,
          file,
          RegExp('Content-Type: (.+)').firstMatch(head)![1]!,
          latin1.encode(body),
        ),
      );
    }
  }
  return (fields: fields, files: files);
}

int n = 0;
void eq(Object? a, Object? b, [String why = '']) {
  n++;
  if ('$a' != '$b') throw 'nhan duoc <$a>, can <$b> $why';
}

Future<void> main() async {
  final mock = MockServer(),
      sizes = <String, List<int>>{},
      types = <String, List<String>>{};
  final gotSteps = <Uint8List>[];
  var gotFace = <Uint8List>[];
  var cut = '';
  final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  http.listen((q) async {
    final b = await q
        .fold(BytesBuilder(), (BytesBuilder x, c) => x..add(c))
        .then((x) => x.takeBytes());
    final type = q.headers.value('content-type') ?? '';
    final auth = q.headers.value('authorization');
    final m = type.startsWith('multipart/') ? parse(b, type) : null;
    if (m != null) {
      sizes[q.uri.path] = [for (final f in m.files) f.bytes.length];
      types[q.uri.path] = [
        for (final f in m.files) '${f.field} ${f.filename} ${f.contentType}',
      ];
      if (q.uri.path.endsWith('/face/step')) {
        gotSteps.add(m.files.single.bytes);
        if (auth != null) throw 'API nay khong can token';
      }
      if (q.uri.path.endsWith('/face')) {
        gotFace = [for (final f in m.files) f.bytes];
      }
    }
    if (b.isNotEmpty && q.contentLength != b.length) throw 'content-length sai';
    final r = ApiRequest(
      q.method,
      q.uri.path,
      token: auth?.replaceFirst('Bearer ', ''),
      json: type.startsWith('application/json')
          ? jsonDecode(utf8.decode(b)) as Json
          : null,
      fields: m?.fields,
      files: m?.files,
      query: q.uri.queryParameters.isEmpty ? null : q.uri.queryParameters,
    );
    if (cut == 'drop') {
      cut = '';
      (await q.response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    final a = await mock.send(r);
    if (cut == 'after') {
      cut = '';
      (await q.response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    q.response.statusCode = a.status;
    q.response.headers.set('X-Request-ID', a.requestId!);
    if (cut == 'html') {
      cut = '';
      q.response.statusCode = 502;
      q.response.headers.set('content-type', 'text/html');
      q.response.write('<html>Bad gateway</html>');
    } else if (a.body != null) {
      q.response.headers.set('content-type', 'application/json; charset=utf-8');
      q.response.write(jsonEncode(a.body));
    }
    await q.response.close();
  });

  final f = AppFlow(
    net: HttpTransport(Uri.parse('http://127.0.0.1:${http.port}')),
    store: MemoryStore(),
    bio: NoBio(),
    now: () => mock.now,
  );
  f.onBug = (e, s) => throw Exception('$e\n$s');
  final rnd = Random(1),
      jpg = Uint8List.fromList(List.generate(400000, (_) => rnd.nextInt(256)));
  final shots = <Uint8List>[];
  Future<Uint8List?> grab() async {
    final b = Uint8List.fromList(
      List.generate(90000, (i) => (i * 31 + i ~/ 7 + shots.length * 50) & 255),
    );
    shots.add(b);
    return b;
  }

  await f.start();
  f.askPhone(Purpose.register);
  await f.sendCode('09771234567');
  await f.enterCode('123456');
  await f.setPin('246810');
  eq(f.screen, Screen.consent);
  await f.beginKyc(agreed: true);
  await f.sendCard(jpg);
  await f.sendCard(jpg);
  eq(f.screen, Screen.review);
  await f.confirmFields({'name': 'မောင်မောင် ကျော်'});
  eq(
    f.fields['name']!.value,
    'မောင်မောင် ကျော်',
    'chu Myanmar phai di va ve nguyen ven',
  );
  await f.scan(grab);
  eq(f.screen, Screen.ready);
  final p = sizes.keys.firstWhere((k) => k.endsWith('/face'));
  eq(types[p], [for (var i = 0; i < 4; i++) 'frames $i.jpg image/jpeg']);
  eq(types['/v1/face/step'], ['frame 3.jpg image/jpeg']);
  eq(gotSteps.length, 4);
  var same = true;
  for (var k = 0; k < 4; k++) {
    same = same && gotFace[k].length == shots[k].length;
    for (var i = 0; same && i < shots[k].length; i++) {
      same = shots[k][i] == gotFace[k][i] && shots[k][i] == gotSteps[k][i];
    }
  }
  eq(same, true, 'anh den server khong doi mot byte, dung thu tu');
  eq(
    types[sizes.keys.firstWhere((k) => k.endsWith('/documents'))]!.single
        .contains('image/jpeg'),
    true,
  );
  await f.submitKyc();
  mock.review('09771234567', approve: true);
  await f.poll();
  eq(f.approved, true);

  f.openForm();
  await f.createTransfer('1000000001', 600000, 'တိုက်ခန်းခ "tháng 12"');
  eq(f.transfer!.note, 'တိုက်ခန်းခ "tháng 12"');
  f.askPin();
  await f.enterPin('246810');
  await f.scan(grab);
  eq(f.screen, Screen.done);
  eq(sizes[sizes.keys.firstWhere((k) => k.endsWith('/confirm'))], [
    90000,
    90000,
    90000,
    90000,
  ]);
  eq(f.accounts.first.balance, 2400000);

  for (final how in ['after', 'drop', 'html']) {
    f.openForm();
    await f.createTransfer('1000000001', 1000, '');
    f.askPin();
    cut = how;
    await f.enterPin('246810');
    if (how == 'drop') {
      eq(f.msg!.key, 'not_sent');
      f.askPin();
      await f.enterPin('246810');
    }
    eq(f.screen, Screen.done, how);
  }
  eq(
    f.accounts.first.balance,
    2397000,
    'ba lan 1.000, moi lan tru dung mot lan',
  );
  await f.showPeriod(Period.thisMonth);
  eq(f.statement.length, 5);
  mock.advance(const Duration(minutes: 16));
  await f.refresh();
  eq(f.screen, Screen.done, 'token het han thi tu lam moi');
  final gone = AppFlow(
    net: HttpTransport(Uri.parse('http://127.0.0.1:1')),
    store: MemoryStore(),
    bio: NoBio(),
  );
  await gone.start();
  gone.askPhone(Purpose.register);
  await gone.sendCode('09771234567');
  eq(gone.msg!.key, 'net');
  await http.close(force: true);
  stdout.writeln('HTTP: $n phep kiem deu dat');
  exit(0);
}

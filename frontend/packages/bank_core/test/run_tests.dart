// Run with: dart run test/run_tests.dart
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bank_core/bank_core.dart';

final img = Uint8List(8);
const pin = '246810',
    pin2 = '135790',
    ph = '09771234567',
    e164 = '+959771234567';

class FakeBio implements Biometrics {
  bool has = true, ok = true;
  @override
  Future<bool> available() async => has;
  @override
  Future<bool> authenticate(String reason) async => ok;
}

Future<Uint8List?> grab() async => img;

/// Passes everything on, and keeps what was sent about a face or a consent.
class Tap implements Transport {
  Tap(this.to);
  final Transport to;
  final sent = <ApiRequest>[];

  /// Something that happens while the request is on its way.
  void Function(ApiRequest)? during;
  @override
  Future<ApiResponse> send(ApiRequest r) {
    during?.call(r);
    if (r.path.contains(RegExp('face|consent|confirm'))) sent.add(r);
    if (sent.length > 2000) sent.clear();
    return to.send(r);
  }
}

class _Odd implements Transport {
  @override
  Future<ApiResponse> send(ApiRequest r) async =>
      ApiResponse(200, {'data': []});
}

class World {
  World() {
    server = MockServer(clock: () => t);
    tap = Tap(server);
    f = _new();
  }

  /// Whether names can be looked up, as in the demo.
  bool names = false;
  AppFlow _new() => AppFlow(
    net: tap,
    store: store,
    bio: bio,
    now: () => server.now,
    finder: names ? server.find : null,
  )..onBug = bug;
  final bugs = <String>[];
  void bug(Object e, StackTrace s) => bugs.add('$e\n$s');
  DateTime t = DateTime.utc(2026, 12, 21, 4, 39);
  final store = MemoryStore();
  final bio = FakeBio();
  late final MockServer server;
  late final Tap tap;
  late AppFlow f;

  /// Kills the app and opens it again on the same phone.
  Future<void> restart() async {
    f = _new();
    await f.start();
  }

  Future<AppFlow> otherPhone() async {
    final g = AppFlow(
      net: server,
      store: MemoryStore(),
      bio: FakeBio()..has = false,
      now: () => server.now,
    );
    await g.start();
    return g;
  }

  void after(Duration d) => server.advance(d);

  /// The next scan goes well, but its photos do not arrive, or the answer to them gets lost.
  void loseFace([String how = 'after']) =>
      server.outages.addAll([...List.filled(5, 'ok'), how]);

  /// The photos sent at the end of the last scan, by their first byte.
  List<int> get photosSent => [
    for (final p
        in tap.sent
            .lastWhere((r) => r.files?.firstOrNull?.field == 'frames')
            .files!)
      p.bytes.first,
  ];
  List<String> get asked => [
    for (final r in tap.sent)
      if (r.path == '/v1/face/step') r.fields!['step']!,
  ];

  /// Up to the face scan of the eKYC.
  Future<void> toFace() async {
    await signUp();
    await cards();
    await f.confirmFields({});
    eq(f.screen, Screen.face);
  }

  /// A new number with a PIN: the papers come next.
  Future<void> signUp() async {
    await f.start();
    f.askPhone(Purpose.register);
    await f.sendCode(ph);
    await f.enterCode('123456');
    await f.setPin(pin);
    eq(f.stack, [Screen.consent]);
  }

  Future<void> cards() async {
    await f.beginKyc(agreed: true);
    await f.sendCard(img);
    await f.sendCard(img);
  }

  Future<void> toReady() async {
    await cards();
    await f.confirmFields({});
    await f.scan(grab);
  }

  Future<void> verified({bool withBio = false}) async {
    await signUp();
    await toReady();
    await f.submitKyc();
    server.review(ph, approve: true);
    await f.poll();
    eq(f.screen, bio.has ? Screen.offerBio : Screen.home);
    if (bio.has) await f.answerBio(withBio);
  }

  Future<void> toConfirm(int amount, {String to = '1000000001'}) async {
    f.openForm();
    await f.createTransfer(to, amount, 'Rent');
  }

  int get balance => f.accounts.first.balance;
  int calls(String s) => server.log.where((l) => l.startsWith(s)).length;
}

final _tests = <(String, Future<void> Function(World))>[];
void test(String name, Future<void> Function(World w) body) =>
    _tests.add((name, body));
int checks = 0;
void eq(Object? a, Object? b, [String why = '']) {
  checks++;
  final same = a is List && b is List ? a.join('|') == b.join('|') : a == b;
  if (!same) throw 'nhan duoc <$a>, can <$b> $why';
}

void yes(bool b, [String why = '']) => eq(b, true, why);

Future<void> main() async {
  // Signing up and in --------------------------------------------------------
  test('Dang ky: so, OTP, PIN, roi den giay to, chua vao duoc trang chu', (
    w,
  ) async {
    await w.f.start();
    eq(w.f.screen, Screen.welcome);
    w.f.askPhone(Purpose.register);
    await w.f.sendCode('12345');
    eq(w.f.msg!.key, 'invalid_phone');
    await w.f.sendCode('၀၉၇၇၁၂၃၄၅၆၇'); // Myanmar digits
    eq(w.f.screen, Screen.otp);
    eq(w.f.otp!.phone, e164);
    await w.f.enterCode('000000');
    eq(w.f.msg!.args['n'], 4);
    await w.f.enterCode('123456');
    eq(w.f.stack, [
      Screen.welcome,
      Screen.phone,
      Screen.newPin,
    ], 'khong quay lai man OTP da dung');
    await w.f.setPin(pin);
    eq(w.f.stack, [Screen.consent]);
    eq(w.f.me!.kyc, KycStatus.none);
    yes(!w.f.me!.canTransfer);
    eq(w.f.accounts.length, 0);
  });
  test('Quay lai xin ma trong 60 giay: dung tiep ma cu', (w) async {
    await w.f.start();
    w.f.askPhone(Purpose.register);
    await w.f.sendCode(ph);
    w.f.back();
    await w.f.sendCode(ph);
    eq(w.f.screen, Screen.otp);
    eq(w.f.msg, null);
    await w.f.resend();
    eq(w.f.stack.where((s) => s == Screen.otp).length, 1);
    w.after(const Duration(seconds: 61));
    await w.f.resend();
    eq(w.calls('POST /auth/register 200'), 2);
  });
  test('OTP sai 5 lan hoac qua 5 phut: phai xin ma moi', (w) async {
    await w.f.start();
    w.f.askPhone(Purpose.register);
    await w.f.sendCode(ph);
    for (var i = 0; i < 5; i++) {
      await w.f.enterCode('111111');
    }
    eq(w.f.msg!.key, 'otp_expired');
    await w.f.enterCode('123456');
    eq(w.f.msg!.key, 'otp_expired', 'ma dung cung khong con dung duoc');
    w.after(const Duration(seconds: 61));
    await w.f.resend();
    w.after(const Duration(minutes: 6));
    await w.f.enterCode('123456');
    eq(w.f.msg!.key, 'otp_expired');
  });
  test('Dat PIN sau 10 phut: lam lai tu so dien thoai', (w) async {
    await w.f.start();
    w.f.askPhone(Purpose.register);
    await w.f.sendCode(ph);
    await w.f.enterCode('123456');
    w.after(const Duration(minutes: 11));
    await w.f.setPin(pin);
    eq(w.f.stack, [Screen.welcome, Screen.phone]);
    eq(w.f.msg!.key, 'too_late');
  });
  test('So da co tai khoan: chuyen sang dang nhap', (w) async {
    await w.signUp();
    final g = await w.otherPhone();
    g.askPhone(Purpose.register);
    await g.sendCode(ph);
    eq(g.screen, Screen.login);
    await g.login(pin);
    eq(g.screen, Screen.consent);
  });
  test('Sai PIN 5 lan: khoa 15 phut, het gio thi vao duoc', (w) async {
    await w.verified();
    await w.f.logout();
    eq(w.f.stack, [Screen.login]);
    for (var i = 4; i > 0; i--) {
      await w.f.login('000000');
      eq(w.f.msg!.args['n'], i);
    }
    await w.f.login('000000');
    eq(w.f.msg!.key, 'pin_locked');
    yes(w.f.pinLock!.isAfter(w.server.now));
    await w.f.login(pin);
    eq(w.f.screen, Screen.login, 'dang khoa thi PIN dung cung khong vao');
    w.after(const Duration(minutes: 15, seconds: 1));
    await w.f.login(pin);
    eq(w.f.screen, Screen.home);
    eq(w.f.pinLock, null);
  });
  test('Tai khoan bi ngan hang khoa: dang xuat va bao lien he', (w) async {
    await w.verified();
    w.server.block(ph);
    await w.f.refresh();
    eq(w.f.stack, [Screen.blocked]);
    eq(w.store.data['access'], null);
  });

  // Tokens -------------------------------------------------------------------
  test('Qua 15 phut: tu lam moi token, chi mot lan cho nhieu request', (
    w,
  ) async {
    await w.verified();
    w.after(const Duration(minutes: 16));
    final before = w.calls('POST /auth/refresh');
    await Future.wait([
      w.f.api.accounts(),
      w.f.api.people(),
      w.f.api.me(),
      w.f.api.kyc(),
    ]);
    eq(w.calls('POST /auth/refresh') - before, 1);
    eq(w.f.stack, [Screen.home]);
  });
  test('Sai PIN khi chuyen tien khong lam refresh token', (w) async {
    await w.verified();
    await w.toConfirm(50000);
    w.f.askPin();
    final before = w.calls('POST /auth/refresh');
    await w.f.enterPin('000000');
    eq(w.f.msg!.key, 'wrong_pin');
    eq(w.f.screen, Screen.pin);
    eq(w.calls('POST /auth/refresh'), before);
  });
  test('Qua 30 ngay: ve dang nhap, giu so dien thoai', (w) async {
    await w.verified();
    w.after(const Duration(days: 31));
    await w.f.refresh();
    eq(w.f.stack, [Screen.login]);
    eq(w.f.phone, e164);
    eq(w.f.msg!.key, 'signed_out');
  });
  test('Mat mang luc refresh: khong bi dang xuat', (w) async {
    await w.verified();
    w.after(const Duration(minutes: 16));
    w.server.outages.addAll(['ok', 'before']);
    await w.f.refresh();
    eq(w.f.msg!.key, 'net');
    eq(w.f.stack, [Screen.home]);
    await w.f.refresh();
    eq(w.f.msg, null);
  });

  // Face ID and fingerprint ----------------------------------------------------
  test('Mo lai app: Face ID dung thi vao, sai thi dung PIN', (w) async {
    await w.verified(withBio: true);
    await w.restart();
    eq(w.f.screen, Screen.login);
    yes(w.f.bioReady);
    w.bio.ok = false;
    await w.f.unlockWithBio();
    eq(w.f.msg!.key, 'bio_failed');
    eq(w.f.screen, Screen.login);
    await w.f.login(pin);
    eq(w.f.screen, Screen.home);
    w.bio.ok = true;
    await w.restart();
    await w.f.unlockWithBio();
    eq(w.f.screen, Screen.home);
  });
  test('Khong bat Face ID: mo lai app phai nhap PIN', (w) async {
    await w.verified();
    await w.restart();
    yes(!w.f.bioReady);
    await w.f.unlockWithBio();
    eq(w.f.screen, Screen.login);
    eq(w.f.msg!.key, 'bio_off');
  });
  test('Dang xuat roi thi Face ID khong mo duoc nua', (w) async {
    await w.verified(withBio: true);
    await w.f.logout();
    yes(!w.f.bioReady);
    await w.f.unlockWithBio();
    eq(w.f.msg!.key, 'bio_first');
    eq(w.f.screen, Screen.login);
    await w.f.login(pin);
    yes(w.f.bioOn, 'lua chon van duoc nho');
  });
  test('Doi sang so khac: lua chon Face ID cu khong theo sang', (w) async {
    await w.verified(withBio: true);
    eq(w.store.data['name'], w.f.me!.fullName);
    await w.f.logout();
    yes(w.f.lastName != null && w.f.myNumber != null, 'man dang nhap co ten');
    w.f.askPhone(Purpose.register);
    await w.f.sendCode('09772222222');
    await w.f.enterCode('123456');
    await w.f.setPin(pin2);
    eq(w.f.screen, Screen.consent);
    yes(!w.f.bioOn);
    eq(w.f.lastName, null, 'ten cua so cu khong duoc hien cho so moi');
    eq(w.f.myNumber, null);
    eq(w.store.data['name'] ?? w.store.data['account'], null);
  });
  test('Roi app qua 5 phut: khoa, mo khoa ve dung man dang lam', (w) async {
    await w.verified(withBio: true);
    await w.toConfirm(50000);
    w.f.paused();
    w.after(const Duration(minutes: 1));
    await w.f.resumed();
    yes(!w.f.locked);
    w.f.paused();
    w.after(const Duration(minutes: 6));
    await w.f.resumed();
    yes(w.f.locked);
    await w.f.unlockWithBio();
    yes(!w.f.locked);
    eq(w.f.screen, Screen.confirm);
  });

  // Forgotten PIN --------------------------------------------------------------
  test('Quen PIN khi chua eKYC: khong quet mat', (w) async {
    await w.signUp();
    await w.f.logout();
    w.f.askPhone(Purpose.reset);
    await w.f.sendCode(ph);
    await w.f.enterCode('123456');
    eq(w.f.screen, Screen.newPin);
    await w.f.setPin(pin2);
    eq(w.f.screen, Screen.consent);
    eq(w.f.msg!.key, 'pin_changed');
  });
  test(
    'Quen PIN khi da duyet: phai quet mat, may khac bi dang xuat, bo khoa PIN',
    (w) async {
      await w.verified();
      final g = await w.otherPhone();
      await g.loginAs(ph, pin);
      eq(g.screen, Screen.home);
      await w.f.logout();
      for (var i = 0; i < 5; i++) {
        await w.f.login('000000');
      }
      w.f.askPhone(Purpose.reset);
      await w.f.sendCode(ph);
      await w.f.enterCode('123456');
      eq(w.f.screen, Screen.facePhoto);
      w.server.faceProblems.add('not_verified');
      await w.f.scan(grab);
      eq(w.f.msg!.args['n'], 2);
      eq(w.f.challenge, null, 'phai xin dong tac moi');
      await w.f.scan(grab);
      eq(w.f.screen, Screen.newPin);
      await w.f.setPin(pin2);
      eq(w.f.screen, Screen.home);
      await g.refresh();
      eq(g.stack, [Screen.login]);
      await g.login(pin);
      eq(g.msg!.key, 'wrong_pin');
      await g.login(pin2);
      eq(g.screen, Screen.home);
    },
  );
  test('Quen PIN voi so chua co tai khoan: chuyen sang dang ky', (w) async {
    await w.f.start();
    w.f.askPhone(Purpose.reset);
    await w.f.sendCode(ph);
    eq(w.f.msg!.key, 'phone_not_registered');
    eq(w.f.purpose, Purpose.register);
    await w.f.sendCode(ph);
    eq(w.f.screen, Screen.otp);
  });
  test('Quet mat sai 3 lan khi quen PIN: khoa 15 phut', (w) async {
    await w.verified();
    await w.f.logout();
    w.f.askPhone(Purpose.reset);
    await w.f.sendCode(ph);
    await w.f.enterCode('123456');
    w.server.faceProblems.addAll([
      'not_verified',
      'no_face',
      'not_verified',
      'not_verified',
    ]);
    for (var i = 0; i < 4; i++) {
      await w.f.scan(grab);
    }
    eq(w.f.msg!.key, 'face_locked');
    await w.f.scan(grab);
    eq(w.f.msg!.key, 'face_locked');
    yes(!w.f.scanning);
  });

  // eKYC -----------------------------------------------------------------------
  test('eKYC tron ven: chup, sua, quet mat, gui, duyet, mo tai khoan', (
    w,
  ) async {
    await w.signUp();
    await w.f.beginKyc(agreed: true);
    eq(w.f.stack, [Screen.consent, Screen.cardFront]);
    await w.f.sendCard(img);
    eq(w.f.screen, Screen.cardBack);
    await w.f.sendCard(img);
    eq(w.f.screen, Screen.review);
    eq(w.f.fields.length, 12);
    yes(w.f.fields['father_name']!.needsReview);
    await w.f.confirmFields({
      'father_name': 'ဦးကျော်ဝင်း',
      'name': w.f.fields['name']!.value,
    });
    yes(w.f.fields['father_name']!.edited);
    yes(!w.f.fields['name']!.edited, 'truong khong doi thi khong gui');
    eq(w.f.screen, Screen.face);
    await w.f.scan(grab);
    eq(w.photosSent.length, 4);
    eq(w.f.screen, Screen.ready);
    await w.f.submitKyc();
    eq(w.f.stack, [Screen.waiting], 'chua duyet thi dung o ngoai');
    yes(w.f.shouldPoll);
    eq(w.store.data['kycToken'], null, 'xoa token phien sau khi gui');
    await w.f.poll();
    eq(w.f.screen, Screen.waiting);
    w.server.review(ph, approve: true);
    await w.f.poll();
    eq(w.f.stack, [Screen.offerBio]);
    eq(w.f.msg!.key, 'kyc_ok');
    await w.f.answerBio(true);
    eq(w.f.stack, [Screen.home]);
    eq(w.balance, 3000000);
    eq(w.f.me!.dob, '1990-05-03');
    yes(
      w.f.me!.nrc!.isNotEmpty &&
          w.f.me!.domicile != null &&
          w.f.me!.occupation != null,
    );
    await w.f.openKyc();
    eq(w.f.stack, [Screen.home], 'duyet roi thi khong mo lai eKYC');
  });
  test('Khong sua gi thi khong goi API sua', (w) async {
    await w.signUp();
    await w.cards();
    await w.f.confirmFields({
      for (final e in w.f.fields.entries) e.key: e.value.value,
    });
    eq(w.calls('PATCH'), 0);
  });
  test('Nam loi anh the deu bao dung va o lai man chup', (w) async {
    await w.signUp();
    await w.f.beginKyc(agreed: true);
    for (final p in [
      'blurry',
      'glare',
      'not_a_card',
      'wrong_side',
      'no_portrait',
    ]) {
      w.server.docProblems.add(p);
      await w.f.sendCard(img);
      eq(w.f.msg!.key, 'p_$p');
      eq(w.f.screen, Screen.cardFront);
    }
  });
  test('Tat app giua chung o tung buoc: mo lai di tiep dung buoc', (w) async {
    await w.signUp();
    Future<void> resumeAt(Screen s) async {
      await w.restart();
      await w.f.login(pin);
      eq(w.f.me!.kyc, KycStatus.inProgress);
      eq(w.f.stack, [Screen.consent]);
      yes(w.f.canResume);
      await w.f.openKyc();
      eq(w.f.stack, [Screen.consent, s]);
    }

    await w.f.beginKyc(agreed: true);
    await resumeAt(Screen.cardFront);
    await w.f.sendCard(img);
    await resumeAt(Screen.cardBack);
    await w.f.sendCard(img);
    await resumeAt(Screen.review);
    await w.f.confirmFields({});
    await resumeAt(Screen.face);
    await w.f.scan(grab);
    await resumeAt(Screen.ready);
    eq(w.calls('POST /me/kyc'), 1, 'khong mo phien moi');
    await w.f.submitKyc();
    eq(w.f.screen, Screen.waiting);
  });
  test('Chup lai mat truoc sau khi quet mat: phai quet mat lai', (w) async {
    await w.signUp();
    await w.toReady();
    w.f.retake(front: true);
    await w.f.sendCard(img);
    eq(w.f.screen, Screen.review);
    await w.f.confirmFields({});
    eq(w.f.screen, Screen.face);
  });
  test('Chup lai mat sau: khong phai quet mat lai', (w) async {
    await w.signUp();
    await w.toReady();
    w.f.retake(front: false);
    await w.f.sendCard(img);
    await w.f.confirmFields({});
    eq(w.f.screen, Screen.ready);
  });
  test('Quet mat sai het luot: van gui duoc ho so', (w) async {
    await w.signUp();
    await w.cards();
    await w.f.confirmFields({});
    w.server.faceProblems.addAll([
      'no_face',
      'not_verified',
      'not_verified',
      'not_verified',
    ]);
    final left = <Object?>[];
    for (var i = 0; i < 4; i++) {
      await w.f.scan(grab);
      left.add(w.f.msg!.args['n']);
    }
    eq(left, [null, 2, 1, null], 'loi ky thuat khong mat luot');
    eq(w.f.screen, Screen.ready);
    eq(w.f.msg!.key, 'face_human');
    await w.f.submitKyc();
    eq(w.f.screen, Screen.waiting);
  });
  // Face scan, step by step ----------------------------------------------------
  test('Quet mat: buoc truoc dung moi sang buoc sau, gui dung anh da dat', (
    w,
  ) async {
    await w.toFace();
    w.server.stepAsks = 3;
    var i = 0;
    final seen = <int>[], good = <int>[];
    w.f.addListener(() {
      if (!w.f.scanning) return;
      if (seen.lastOrNull != w.f.step) seen.add(w.f.step);
      if (w.f.good) good.add(w.f.step);
    });
    await w.f.scan(() async => Uint8List.fromList([++i]));
    eq(w.asked, ['0', '0', '0', '1', '1', '1', '2', '2', '2', '3', '3', '3']);
    eq(seen, [0, 1, 2, 3]);
    eq(good, [0, 1, 2], 'buoc cuoi thi gui luon');
    eq(w.photosSent, [3, 6, 9, 12], 'dung tam anh server da nhan');
    eq(w.f.screen, Screen.ready);
    yes(!w.f.scanning && w.f.challenge == null);
    final step = w.tap.sent.firstWhere((r) => r.path == '/v1/face/step');
    eq(step.token, null, 'API nay khong can token');
    eq(step.files!.single.field, 'frame');
  });
  test('Hoi tung buoc nhieu hon 30 lan mot phut: khong dung gioi han phien', (
    w,
  ) async {
    await w.toFace();
    w.server.stepAsks = 12;
    await w.f.scan(grab);
    eq(w.asked.length, 48);
    eq(w.f.screen, Screen.ready);
  });
  test('Goi y chi hien sau 1,5 giay, het khi lam dung', (w) async {
    await w.toFace();
    w.server.stepHints.addAll([
      ...List.filled(5, 'wrong_way'),
      'not_yet',
      'too_close',
    ]);
    final seen = <String>[];
    Future<Uint8List?> slow() async {
      w.after(const Duration(milliseconds: 400));
      seen.add('${w.f.step}${w.f.hint}');
      return img;
    }

    await w.f.scan(slow);
    eq(seen, [
      '0', '0', '0', '0', // 1.2 s: still nothing
      '0wrong_way', '0wrong_way', '0', '0too_close', '1', '2', '3',
    ]);
    eq(w.f.screen, Screen.ready);
  });
  // The person holds still 0.8 s after the server has seen the step; a photo is taken every 0.4 s.
  Future<Uint8List?> Function() paced(World w, List<String> seen) {
    w.f.pace = const ScanPace(
      read: Duration.zero,
      ask: Duration.zero,
      hold: Duration(milliseconds: 800),
      good: Duration.zero,
    );
    var i = 0;
    return () async {
      w.after(const Duration(milliseconds: 400));
      seen.add('${w.f.step}${w.f.holding ? 'h' : ''}${w.f.hint}');
      return Uint8List.fromList([++i]);
    };
  }

  test('Giu yen: dat roi con cho 0,8 giay, gui tam anh moi nhat', (w) async {
    await w.toFace();
    w.server.stepAsks = 2;
    final seen = <String>[];
    await w.f.scan(paced(w, seen));
    eq(seen, [
      for (var s = 0; s < 4; s++) ...['$s', '$s', '${s}h', '${s}h'],
    ]);
    eq(w.photosSent, [4, 8, 12, 16], 'anh luc da giu yen, khong phai luc quay');
    eq(w.f.screen, Screen.ready);
    yes(!w.f.holding);
  });
  test('Giu yen: roi tu the qua som thi lam lai, qua 2 lan thi cho qua', (
    w,
  ) async {
    await w.toFace();
    w.server.stepSlips.add('wrong_way');
    var seen = <String>[];
    await w.f.scan(paced(w, seen));
    eq(seen.take(6).toList(), ['0', '0h', '0', '0h', '0h', '1']);
    eq(w.photosSent.first, 5);
    eq(w.f.screen, Screen.ready);
  });
  test('Giu yen: ai kho giu yen van qua duoc, bang tam anh da dat', (w) async {
    await w.toFace();
    final seen = <String>[], grab = paced(w, seen);
    await w.f.scan(() {
      // Good, wrong, good, wrong …
      if (seen.length.isOdd) w.server.stepSlips.add('no_face');
      return grab();
    });
    eq(seen.take(7).toList(), ['0', '0h', '0', '0h', '0no_face', '0h', '1']);
    eq(w.photosSent.first, 5, 'tam anh dat gan nhat');
    eq(w.f.screen, Screen.ready);
  });
  test('Giu yen: server khong cho hoi lai buoc da dat thi sang buoc sau', (
    w,
  ) async {
    await w.toFace();
    w.server.stepOnce = true;
    var seen = <String>[];
    await w.f.scan(paced(w, seen));
    eq(seen, [
      for (var s = 0; s < 4; s++) ...['$s', '${s}h'],
    ]);
    eq(w.photosSent, [1, 3, 5, 7]);
    eq(w.f.screen, Screen.ready);
  });
  test('Giu yen: server quen cac buoc truoc thi di lai tu dau', (w) async {
    await w.toFace();
    final seen = <String>[], grab = paced(w, seen);
    await w.f.scan(() {
      if (seen.length == 1) w.server.stepErrors.add('bad_step');
      return grab();
    });
    eq(seen.take(5).toList(), ['0', '0h', '1', '0', '0h']);
    eq(w.photosSent.first, 6);
    eq(w.f.screen, Screen.ready);
  });
  test('Giu yen: roi man hinh giua chung thi dung han', (w) async {
    await w.toFace();
    final seen = <String>[], grab = paced(w, seen);
    await w.f.scan(() async {
      if (w.f.holding) w.f.stopScan();
      return grab();
    });
    yes(!w.f.scanning && !w.f.holding && !w.f.good);
    eq(w.f.screen, Screen.face);
  });
  test('Moi goi y va loi deu co chu hai ngon ngu', (w) async {
    for (final k in [
      for (final h in [
        'wrong_way',
        'too_close',
        'not_facing_camera',
        'no_face',
        'multiple_faces',
        'face_too_small',
        'bad_light',
      ])
        'h_$h',
      'p_bad_light', 'p_cut_off', 'scan_slow', 'consent_new', //
      'recipient_unavailable', 'deletion_requested',
    ]) {
      yes(text('en', k) != k && text('my', k) != text('en', k), k);
    }
  });
  test('Qua 100 giay chua xong: dung, moi lam lai, khong mat luot', (w) async {
    await w.toFace();
    w.server.stepAsks = 100000;
    await w.f.scan(() async {
      w.after(const Duration(seconds: 1));
      return img;
    });
    eq(w.f.msg!.key, 'scan_slow');
    eq(w.asked.length, 100);
    yes(!w.f.scanning && w.f.challenge == null && !w.f.canResend);
    eq(w.server.log.where((l) => l.contains('/face ')).length, 0);
    w.server.stepAsks = 1;
    await w.f.scan(grab);
    eq(w.f.screen, Screen.ready);
    eq(w.f.faceLeft, 3);
  });
  test('bad_step: di lai tu buoc 0 voi anh moi', (w) async {
    await w.toFace();
    var i = 0;
    await w.f.scan(() async {
      if (++i == 3) w.server.stepErrors.add('bad_step');
      return Uint8List.fromList([i]);
    });
    eq(w.asked, ['0', '1', '2', '0', '1', '2', '3']);
    eq(w.photosSent, [4, 5, 6, 7], 'khong dung lai anh cu');
    eq(w.f.screen, Screen.ready);
  });
  test('Mat mang, server ban, anh hong, hoi nhanh qua: bo qua vai lan', (
    w,
  ) async {
    await w.toFace();
    w.server.outages.addAll(['ok', 'before', 'after', 'gateway']);
    var i = 0;
    await w.f.scan(() async {
      if (++i == 6) {
        w.server.stepErrors.addAll([
          'invalid_image',
          'rate_limited',
          'engine_unavailable',
        ]);
      }
      return img;
    });
    eq(w.f.screen, Screen.ready);
    eq(w.f.msg, null);
  });
  test('Mat mang han giua chung: dung va bao, lam lai duoc', (w) async {
    await w.toFace();
    w.server.outages.addAll(['ok', 'ok', ...List.filled(6, 'before')]);
    await w.f.scan(grab);
    eq(w.f.msg!.key, 'net');
    eq(w.f.screen, Screen.face);
    yes(!w.f.scanning && w.f.challenge == null);
    await w.f.scan(grab);
    eq(w.f.screen, Screen.ready);
  });
  test('Thu thach mat hieu luc giua chung: xin cai moi', (w) async {
    await w.toFace();
    var i = 0;
    await w.f.scan(() async {
      if (++i == 3) w.after(const Duration(seconds: 125));
      return img;
    });
    eq(w.f.msg!.key, 'challenge_invalid');
    eq(w.f.challenge, null);
    eq(w.f.screen, Screen.face);
  });
  test('May anh khong ra anh: dung va bao', (w) async {
    await w.toFace();
    await w.f.scan(() async => null);
    eq(w.f.msg!.key, 'cam_error');
    eq(w.asked, []);
    yes(!w.f.scanning);
    await w.f.scan(() async => throw StateError('camera'));
    eq(w.f.msg!.key, 'unknown');
    yes(!w.f.scanning);
    eq(w.bugs.length, 1);
    w.bugs.clear();
  });
  test('Thoat, khoa may, mat camera giua luc quet: dung han, khong gui gi', (
    w,
  ) async {
    await w.toFace();
    for (final how in ['back', 'stop', 'lock']) {
      var i = 0;
      await w.f.scan(() async {
        if (++i == 3) {
          if (how == 'back') w.f.back();
          if (how == 'stop') w.f.stopScan('cam_error');
          if (how == 'lock') {
            w.f.paused();
            w.after(const Duration(minutes: 6));
            await w.f.resumed();
          }
        }
        return img;
      });
      yes(!w.f.scanning && w.f.challenge == null && w.f.step == 0, how);
      eq(i, 3, how);
      eq(w.server.log.where((l) => l.contains('/face ')).length, 0, how);
      if (how == 'back') {
        eq(w.f.screen, Screen.consent);
        await w.f.openKyc();
      }
      if (how == 'stop') eq(w.f.msg!.key, 'cam_error');
      if (how == 'lock') {
        yes(w.f.locked);
        await w.f.login(pin);
      }
      eq(w.f.screen, Screen.face, how);
    }
    await w.f.scan(grab);
    eq(w.f.screen, Screen.ready);
  });
  test('Thoat luc cau tra loi dang tren duong: khong con gi sot lai', (
    w,
  ) async {
    await w.toFace();
    for (final at in ['0', '2', '3']) {
      w.tap.during = (r) {
        if (r.path == '/v1/face/step' && r.fields!['step'] == at) w.f.back();
      };
      w.tap.sent.clear();
      await w.f.scan(grab);
      eq(w.asked.last, at);
      eq(w.f.screen, Screen.consent);
      yes(!w.f.scanning && !w.f.good && !w.f.canResend, at);
      eq([w.f.step, w.f.hint, w.f.challenge, w.f.msg], [0, '', null, null]);
      eq(w.server.log.where((l) => l.contains('/face ')).length, 0);
      await w.f.openKyc();
    }
    w.tap.during = null;
    w.tap.sent.clear();
    await w.f.scan(() async {
      w.f.back();
      return img;
    });
    eq(w.asked, [], 'da thoat thi khong gui anh vua chup');
  });
  test('Dang quet thi viec khac khong chen vao duoc', (w) async {
    await w.toFace();
    var i = 0;
    await w.f.scan(() async {
      if (++i == 2) {
        await w.f.scan(grab);
        await w.f.submitKyc();
        await w.f.openKyc();
        w.f.open(Screen.details);
        w.f.askPhone(Purpose.register);
        w.f.useAnotherNumber();
        eq(w.f.stack, [Screen.consent, Screen.face]);
      }
      return img;
    });
    eq(w.f.screen, Screen.ready);
    eq(w.server.log.where((l) => l.contains('/face/challenge')).length, 1);
  });
  test('Khung hinh tu camera: xoay dung chieu, anh ra la JPEG', (w) async {
    const n = 48, m = 32; // upright: 32 wide, 48 high
    int lum(int x, int y) => (x * 7 + y * 3) & 255;
    int col(int x, int y, int k) => 60 + (x * 5 + y * 2 + k * 40) % 130;
    (Uint8List, int, int) plane(
      int w,
      int h,
      int turn,
      int step,
      int pad,
      int Function(int, int) at,
    ) {
      // What a sensor lying on its side gives: the upright picture turned back.
      final (sw, sh) = turn % 180 == 0 ? (w, h) : (h, w);
      final row = sw * step + pad, b = Uint8List(row * sh);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final (sx, sy) = switch (turn) {
            90 => (y, w - 1 - x),
            180 => (w - 1 - x, h - 1 - y),
            270 => (h - 1 - y, x),
            _ => (x, y),
          };
          b[sy * row + sx * step] = at(x, y);
        }
      }
      return (b, row, step);
    }

    CameraFrame frame(int turn, int step, int pad) =>
        CameraFrame(turn % 180 == 0 ? m : n, turn % 180 == 0 ? n : m, [
          plane(m, n, turn, 1, pad, lum),
          plane(m ~/ 2, n ~/ 2, turn, step, pad, (x, y) => col(x, y, 0)),
          plane(m ~/ 2, n ~/ 2, turn, step, pad, (x, y) => col(x, y, 1)),
        ], turn: turn);
    final up = jpegOf(frame(0, 1, 0));
    eq(up.take(3).toList(), [0xFF, 0xD8, 0xFF]);
    eq(up.skip(up.length - 2).toList(), [0xFF, 0xD9]);
    final at = [
      for (var i = 0; i < up.length - 1; i++)
        if (up[i] == 0xFF && up[i + 1] == 0xC0) i,
    ].first;
    eq([up[at + 6], up[at + 8]], [n, m], 'cao, rong');
    for (final turn in [90, 180, 270]) {
      for (final (step, pad) in [(1, 0), (2, 16)]) {
        eq(jpegOf(frame(turn, step, pad)), up, 'xoay $turn');
      }
    }
  });

  // Consent --------------------------------------------------------------------
  test('Noi dung dong y lay tu server, chua dong y thi khong mo phien', (
    w,
  ) async {
    await w.signUp();
    eq(w.f.terms!.version, '2026-12-23');
    eq(w.f.terms!.lang, 'en');
    yes(w.f.terms!.due && w.f.terms!.text.contains('\n- '));
    eq(w.f.terms!.lines.map((l) => l.$1).toList(), [
      false, true, true, true, true, false, //
    ]);
    yes(w.f.terms!.lines.every((l) => l.$2.isNotEmpty && l.$2[0] != '-'));
    await w.f.beginKyc();
    eq(w.f.screen, Screen.consent);
    eq(w.calls('POST /me/'), 0);
    await w.f.beginKyc(agreed: true);
    eq(w.f.screen, Screen.cardFront);
    eq(w.server.log.where((l) => l.startsWith('POST /me/')).toList(), [
      'POST /me/consents 200',
      'POST /me/kyc 200',
    ]);
    eq(
      '${w.tap.sent.last.json}',
      '{type: ekyc, version: 2026-12-23, lang: en}',
    );
  });
  test('Da dong y roi thi khong hoi lai; ra ban moi thi hoi lai', (w) async {
    await w.signUp();
    await w.cards();
    w.after(const Duration(minutes: 31));
    await w.f.confirmFields({'name': 'x'});
    eq(w.f.msg!.key, 'kyc_restart', 'tai noi dung khong xoa thong bao');
    yes(!w.f.terms!.due);
    await w.f.beginKyc();
    eq(w.f.screen, Screen.cardFront);
    eq(w.calls('POST /me/consents'), 1);

    w.server.termsVersion = '2027-01-15';
    w.after(const Duration(minutes: 31));
    await w.f.sendCard(img);
    eq(w.f.stack, [Screen.consent]);
    yes(w.f.terms!.due, 'ban moi: phai dong y lai');
    await w.f.beginKyc();
    eq(w.f.stack, [Screen.consent]);
    await w.f.beginKyc(agreed: true);
    eq(w.f.screen, Screen.cardFront);
    eq(w.calls('POST /me/consents'), 2);
  });
  test('Noi dung doi dung luc khach dang doc: hien ban moi, phai doc lai', (
    w,
  ) async {
    await w.signUp();
    w.server.termsVersion = 'b';
    await w.f.beginKyc(agreed: true); // consent_outdated
    eq(w.f.stack, [Screen.consent]);
    eq(w.f.msg!.key, 'consent_new');
    eq(w.f.terms!.version, 'b');
    yes(w.f.terms!.due);
    eq(w.calls('POST /me/kyc'), 0);
    await w.f.beginKyc(agreed: true);
    eq(w.f.screen, Screen.cardFront);
    w.after(const Duration(minutes: 31));
    await w.f.sendCard(img);
    yes(!w.f.terms!.due);
    w.server.termsVersion = 'c';
    await w.f.beginKyc(); // consent_required
    eq(w.f.stack, [Screen.consent]);
    eq(w.f.msg!.key, 'consent_new');
    eq(w.f.terms!.version, 'c');
    yes(w.f.terms!.due);
  });
  test('Doi ngon ngu: noi dung doi theo, gui dung ngon ngu da hien', (w) async {
    await w.signUp();
    final a = w.f.setLang('my'), b = w.f.setLang('en'), c = w.f.setLang('my');
    await Future.wait([a, b, c]);
    eq(w.f.terms!.lang, 'my');
    yes(!w.f.termsLoading);
    await w.f.beginKyc(agreed: true);
    eq(w.tap.sent.last.json!['lang'], 'my');
    await w.f.setLang('en');
    eq(w.f.terms, null, 'dang chup the thi khong tai');
  });
  test('Khong tai duoc noi dung: bao, thu lai duoc, khong bat dau bua', (
    w,
  ) async {
    await w.signUp();
    await w.f.logout();
    // login, me, then the text
    w.server.outages.addAll(['ok', 'ok', 'before']);
    await w.f.login(pin);
    eq(w.f.stack, [Screen.consent]);
    eq(w.f.terms, null);
    eq(w.f.msg!.key, 'net');
    yes(!w.f.termsLoading);
    await w.f.loadTerms(again: true);
    eq(w.f.msg, null);
    yes(w.f.terms!.due);
    w.server.outages.add('after');
    await w.f.beginKyc(agreed: true);
    eq(w.f.msg!.key, 'net');
    await w.f.beginKyc(agreed: true);
    eq(w.f.screen, Screen.cardFront);
  });
  test('Server khong bat dong y: khong hoi', (w) async {
    w.server.termsNeeded = false;
    await w.signUp();
    yes(!w.f.terms!.due);
    await w.f.beginKyc();
    eq(w.f.screen, Screen.cardFront);
    eq(w.calls('POST /me/consents'), 0);
  });
  test('Con phien do: khong hoi dong y, di tiep', (w) async {
    await w.signUp();
    await w.cards();
    w.server.termsVersion = 'b';
    await w.restart();
    final n = w.calls('GET /me/consents');
    await w.f.login(pin);
    eq(w.f.stack, [Screen.consent]);
    yes(w.f.canResume);
    await w.f.openKyc();
    eq(w.f.screen, Screen.review);
    eq(w.calls('GET /me/consents'), n);
  });
  test('Dang tai noi dung thi dang xuat: cau tra loi cu bi bo', (w) async {
    await w.signUp();
    final slow = w.f.loadTerms();
    yes(w.f.termsLoading);
    await w.f.logout();
    await slow;
    eq(w.f.terms, null);
    yes(!w.f.termsLoading);
    eq(w.f.stack, [Screen.login]);
  });
  test('Phien qua 30 phut: bao va lam lai tu dau', (w) async {
    await w.signUp();
    await w.cards();
    w.after(const Duration(minutes: 31));
    await w.f.confirmFields({'name': 'မောင်'});
    eq(w.f.stack, [Screen.consent]);
    eq(w.f.msg!.key, 'kyc_restart');
    yes(!w.f.canResume);
    await w.f.beginKyc(agreed: true);
    eq(w.f.screen, Screen.cardFront);
    await w.f.sendCard(img);
    eq(w.f.screen, Screen.cardBack);
  });
  test('Lam do tren may khac: khong co token phien thi mo phien moi', (
    w,
  ) async {
    await w.signUp();
    await w.cards();
    final g = await w.otherPhone();
    await g.loginAs(ph, pin);
    eq(g.stack, [Screen.consent]);
    eq(g.msg!.key, 'kyc_restart');
    yes(!g.canResume);
    await g.beginKyc(agreed: true);
    eq(g.screen, Screen.cardFront);
  });
  test('Mat mang luc gui ho so: gui lai duoc, khong gui hai ho so', (w) async {
    await w.signUp();
    await w.toReady();
    w.server.outages.add('after');
    await w.f.submitKyc();
    eq(w.f.msg!.key, 'net');
    eq(w.f.screen, Screen.ready);
    await w.f.submitKyc();
    eq(w.f.screen, Screen.waiting);
  });
  test('Da gui tu lan truoc ma app chua biet: sang man cho duyet', (w) async {
    await w.signUp();
    await w.toReady();
    w.server.outages.add('after');
    await w.f.submitKyc();
    w.f.retake(front: true);
    await w.f.sendCard(img); // session_closed
    eq(w.f.stack, [Screen.waiting]);
  });
  test('Ho so bi tu choi: co ly do, lam lai va duoc duyet', (w) async {
    await w.signUp();
    await w.toReady();
    await w.f.submitKyc();
    w.server.review(ph, approve: false);
    await w.f.poll();
    eq(w.f.screen, Screen.waiting);
    eq(w.f.me!.kyc, KycStatus.rejected);
    yes(!w.f.shouldPoll);
    eq(
      reasonText('en', w.f.me!.reasons.first),
      'Not clear on the photo: NRC number',
    );
    await w.f.openKyc();
    eq(w.f.stack, [Screen.waiting, Screen.consent]);
    await w.f.beginKyc(agreed: true);
    eq(w.f.screen, Screen.cardFront);
    await w.f.sendCard(img);
    await w.f.sendCard(img);
    await w.f.confirmFields({});
    await w.f.scan(grab);
    await w.f.submitKyc();
    w.server.review(ph, approve: true);
    await w.f.poll();
    yes(w.f.approved);
  });
  test('Chua duyet thi khong co duong nao vao trong app', (w) async {
    const inside = [
      Screen.statement,
      Screen.people,
      Screen.profile,
      Screen.home,
    ];
    Future<void> tryAll(Screen at) async {
      w.f.openTransfer();
      w.f.openChangePhone();
      await w.f.openNotices();
      for (final s in inside) {
        await w.f.tab(s);
      }
      eq(w.f.stack, [at]);
    }

    await w.signUp();
    await tryAll(Screen.consent);
    await w.restart();
    await w.f.login(pin);
    await tryAll(Screen.consent);
    await w.toReady();
    await w.f.submitKyc();
    await tryAll(Screen.waiting);
    await w.restart();
    await w.f.login(pin);
    await tryAll(Screen.waiting);
    w.server.review(ph, approve: false);
    await w.f.poll();
    await tryAll(Screen.waiting);
    await w.f.logout();
    await w.f.login(pin);
    eq(w.f.stack, [Screen.waiting], 'bi tu choi: dang nhap lai thay ly do');
    eq(w.f.me!.kyc, KycStatus.rejected);
  });
  test('Duyet luc app dang tat: dang nhap la vao thang, co ten', (w) async {
    await w.signUp();
    await w.toReady();
    await w.f.submitKyc();
    eq(w.f.lastName, null, 'chua duyet thi chua luu ten');
    await w.restart();
    w.server.review(ph, approve: true);
    await w.f.login(pin);
    eq(w.f.screen, Screen.offerBio);
    await w.f.answerBio(false);
    eq(w.f.stack, [Screen.home]);
    await w.restart();
    eq(w.f.screen, Screen.login);
    eq(w.f.lastName, 'မောင်မောင်');
  });

  // Sign-in screen, QR -----------------------------------------------------------
  test('Server duyet ngay luc gui: vao thang, khong qua man cho', (w) async {
    w.server.autoApprove = Duration.zero;
    await w.signUp();
    await w.toReady();
    await w.f.submitKyc();
    eq(w.f.stack, [Screen.offerBio]);
    eq(w.f.msg!.key, 'kyc_ok');
    await w.f.answerBio(false);
    eq(w.f.stack, [Screen.home]);
    eq(w.balance, 3000000);
  });
  test('Server duyet sau vai giay: chi thay man kiem tra ngan', (w) async {
    w.server.autoApprove = const Duration(seconds: 3);
    await w.signUp();
    await w.toReady();
    await w.f.submitKyc();
    eq(w.f.screen, Screen.waiting);
    yes(w.f.checking);
    w.after(const Duration(seconds: 2));
    await w.f.poll();
    yes(w.f.checking);
    w.after(const Duration(seconds: 2));
    await w.f.poll();
    eq(w.f.stack, [Screen.offerBio]);
    yes(!w.f.checking);
  });
  test('Khong duyet ngay: qua 15 giay thi bao cho, van tu vao khi duyet', (
    w,
  ) async {
    await w.signUp();
    await w.toReady();
    await w.f.submitKyc();
    yes(w.f.checking);
    var told = 0;
    w.f.addListener(() => told++);
    w.after(const Duration(seconds: 16));
    await w.f.poll();
    yes(!w.f.checking && told > 0, 'man hinh duoc ve lai');
    eq(w.f.screen, Screen.waiting);
    await w.restart();
    await w.f.login(pin);
    eq(w.f.screen, Screen.waiting);
    yes(!w.f.checking, 'mo lai app thi khong hien man kiem tra nua');
    w.server.review(ph, approve: true);
    await w.f.poll();
    eq(w.f.screen, Screen.offerBio);
  });
  test('Ho so can nguoi xem: sua ten, hoac quet mat khong khop', (w) async {
    w.server.autoApprove = Duration.zero;
    await w.signUp();
    await w.cards();
    await w.f.confirmFields({'name': 'မောင်'});
    await w.f.scan(grab);
    await w.f.submitKyc();
    eq(w.f.screen, Screen.waiting, 'sua ten');
    final v = World();
    v.server.autoApprove = Duration.zero;
    await v.signUp();
    await v.cards();
    await v.f.confirmFields({'height': '5 ft 7'});
    v.server.faceProblems.addAll([
      'not_verified',
      'not_verified',
      'not_verified',
    ]);
    for (var i = 0; i < 3; i++) {
      await v.f.scan(grab);
    }
    await v.f.submitKyc();
    eq(v.f.screen, Screen.waiting, 'mat khong khop');
  });
  test('QR: ma cua minh doc lai duoc, ma la bi tu choi', (w) async {
    await w.verified();
    final mine = w.f.myNumber!;
    eq(mine, w.f.accounts.first.number);
    eq(accountInQr(qrFor(mine)), mine);
    for (final x in [
      '',
      'https://a.b',
      mine,
      'demobank://pay?to=12',
      'demobank://pay?to=1000000001&amount=5',
      'demobank://pay?to=abc1234567',
    ]) {
      eq(accountInQr(x), null, x);
    }
    w.f.openQr(mine: false);
    yes(!w.f.scanned('https://a.b'));
    eq(w.f.msg!.key, 'qr_unknown');
    yes(!w.f.scanned(qrFor(mine)));
    eq(w.f.msg!.key, 'same_account');
    eq(w.f.stack, [Screen.home, Screen.qr]);
    yes(w.f.scanned(qrFor('1000000001')));
    eq(w.f.stack, [Screen.home, Screen.transfer]);
    eq(w.f.typed, '1000000001');
    eq(w.f.msg, null);
    w.f.openQr(mine: true);
    yes(!w.f.scanned(qrFor('1000000001')), 'dang mo ma cua minh');
    w.f.back();
    eq(w.f.screen, Screen.transfer);
    eq(w.f.typed, '1000000001');
    // Between the camera, my code and a photo there is always one way back.
    await w.f.tab(Screen.home);
    w.f.openQr(mine: true);
    w.f.openQr(mine: false);
    w.f.openQr(mine: true);
    eq(w.f.stack, [Screen.home, Screen.qrMine]);
    w.f.back();
    w.f.openQr(mine: false);
    w.f.openQr(mine: true);
    w.f.back();
    eq(w.f.stack, [Screen.home, Screen.qr]);
  });
  test('Quet QR truoc khi dang nhap: vao xong mo san chuyen tien', (w) async {
    await w.verified(withBio: true);
    final mine = w.f.myNumber;
    await w.restart();
    eq(w.f.myNumber, mine, 'ma cua minh mo duoc khi chua dang nhap');
    w.f.openQr(mine: true);
    w.f.back();
    w.f.openQr(mine: false);
    yes(w.f.scanned(qrFor('1000000002')));
    eq(w.f.stack, [Screen.login]);
    eq(w.f.msg!.key, 'qr_sign_in');
    await w.f.login('000000');
    eq(w.f.msg!.key, 'wrong_pin');
    await w.f.unlockWithBio();
    eq(w.f.stack, [Screen.home, Screen.transfer]);
    eq(w.f.typed, '1000000002');
    await w.f.logout();
    await w.f.login(pin);
    eq(w.f.stack, [Screen.home], 'chi dung mot lan');
    await w.restart();
    w.f.transferAfterSignIn();
    await w.f.login(pin);
    eq(w.f.stack, [Screen.home, Screen.send]);
    eq(w.f.typed, '');
    await w.restart();
    w.f.transferAfterSignIn();
    w.f.useAnotherNumber();
    await w.f.loginAs(ph, pin);
    eq(w.f.stack, [Screen.home]);
  });
  test('QR quet khi ho so chua duyet: van bi chan o ngoai', (w) async {
    await w.signUp();
    await w.restart();
    w.f.openQr(mine: false);
    yes(w.f.scanned(qrFor('1000000002')));
    await w.f.login(pin);
    eq(w.f.stack, [Screen.consent]);
  });
  test('Chuyen 50.000: chi hoi PIN', (w) async {
    await w.verified();
    await w.toConfirm(50000);
    eq(w.f.screen, Screen.confirm);
    eq(w.f.transfer!.toName, 'ဒေါ်အေးအေး');
    eq(w.balance, 3000000, 'tao lenh chua tru tien');
    w.f.askPin();
    await w.f.enterPin(pin);
    eq(w.f.stack, [Screen.home, Screen.done]);
    eq(w.balance, 2950000);
    eq(w.f.recent.first.amount, 50000);
    eq(w.f.weekOut, 50000);
  });
  test('Moc 500.000: 499.999 chi PIN, 500.000 them khuon mat', (w) async {
    await w.verified();
    await w.toConfirm(499999);
    yes(!w.f.transfer!.needsFace);
    await w.toConfirm(500000);
    yes(w.f.transfer!.needsFace);
    w.f.askPin();
    await w.f.enterPin(pin);
    eq(w.f.screen, Screen.facePhoto);
    eq(w.balance, 3000000);
    await w.f.scan(grab);
    eq(w.f.screen, Screen.done);
    eq(w.balance, 2500000);
  });
  test('Chuyen tien: quet theo dung danh sach dong tac server gui', (w) async {
    await w.verified();
    for (final (moves, asked) in [
      (<String>[], ['0']),
      (['move_closer'], ['0', '1']),
      (null, ['0', '1', '2', '3']),
    ]) {
      w.server.payMoves = moves;
      await w.toConfirm(500000);
      w.f.askPin();
      await w.f.enterPin(pin);
      eq(w.f.screen, Screen.facePhoto);
      w.tap.sent.clear();
      await w.f.scan(grab);
      eq(w.asked, asked);
      eq(w.photosSent.length, asked.length);
      eq(w.f.screen, Screen.done);
    }
    eq(w.balance, 1500000);
  });
  test('Quet mat truot roi dat: tien tru mot lan', (w) async {
    await w.verified();
    await w.toConfirm(1000000);
    w.f.askPin();
    await w.f.enterPin(pin);
    w.server.faceProblems.addAll(['not_verified', 'multiple_faces']);
    await w.f.scan(grab);
    eq(w.f.msg!.key, 'p_not_owner');
    await w.f.scan(grab);
    eq(w.f.msg!.key, 'p_multiple_faces');
    await w.f.scan(grab);
    eq(w.f.screen, Screen.done);
    eq(w.balance, 2000000);
  });
  test('Sai PIN o lenh can khuon mat: quay ve man PIN', (w) async {
    await w.verified();
    await w.toConfirm(1000000);
    w.f.askPin();
    await w.f.enterPin('000000');
    await w.f.scan(grab);
    eq(w.f.stack, [Screen.home, Screen.transfer, Screen.confirm, Screen.pin]);
    eq(w.f.msg!.args['n'], 4);
    await w.f.enterPin(pin);
    eq(w.f.screen, Screen.facePhoto);
    await w.f.scan(grab);
    eq(w.f.screen, Screen.done);
  });
  test('Mat mang, tien DA tru: bao thanh cong, khong tru lan hai', (w) async {
    await w.verified();
    await w.toConfirm(50000);
    w.f.askPin();
    w.server.outages.add('after');
    await w.f.enterPin(pin);
    eq(w.f.screen, Screen.done);
    eq(w.balance, 2950000);
  });
  test('Mat mang, tien CHUA tru: cho thu lai cung lenh', (w) async {
    await w.verified();
    await w.toConfirm(50000);
    final id = w.f.transfer!.id;
    w.f.askPin();
    w.server.outages.add('before');
    await w.f.enterPin(pin);
    eq(w.f.screen, Screen.confirm);
    eq(w.f.msg!.key, 'not_sent');
    w.f.askPin();
    await w.f.enterPin(pin);
    eq(w.f.screen, Screen.done);
    eq(w.f.transfer!.id, id);
    eq(w.balance, 2950000);
  });
  test('Mat mang keo dai: khoa man, bat kiem tra truoc', (w) async {
    await w.verified();
    await w.toConfirm(50000);
    w.f.askPin();
    w.server.outages.addAll(['after', 'before']);
    await w.f.enterPin(pin);
    yes(w.f.unsure);
    eq(w.f.msg!.key, 'unsure');
    yes(!w.f.canGoBack);
    w.f.askPin();
    w.f.openTransfer();
    await w.f.tab(Screen.home);
    eq(w.f.screen, Screen.confirm, 'khong roi man khi chua biet ket qua');
    await w.f.checkTransfer();
    eq(w.f.screen, Screen.done);
    eq(w.balance, 2950000);
  });
  test('Cong mang tra 502 luc xac nhan: hoi lai server, khong tru hai lan', (
    w,
  ) async {
    await w.verified();
    await w.toConfirm(50000);
    w.f.askPin();
    w.server.outages.add('gateway');
    await w.f.enterPin(pin);
    eq(w.f.screen, Screen.done);
    eq(w.balance, 2950000);
    await w.toConfirm(50000);
    w.f.askPin();
    w.server.outages.addAll(['gateway', 'gateway']);
    await w.f.enterPin(pin);
    yes(w.f.unsure);
    await w.f.checkTransfer();
    eq(w.f.screen, Screen.done);
    eq(w.balance, 2900000);
  });
  test('Gui anh mat xong mat cau tra loi: gui lai anh cu, khong quet lai', (
    w,
  ) async {
    await w.toFace();
    for (final how in ['before', 'after']) {
      w.loseFace(how);
      await w.f.scan(grab);
      eq(w.f.msg!.key, 'net');
      yes(w.f.canResend, 'con thu thach thi con gui lai duoc');
      final n = w.asked.length;
      await w.f.sendFace();
      eq(w.asked.length, n);
      eq(w.f.screen, Screen.ready);
      eq(w.f.msg, null);
      yes(!w.f.canResend);
      if (how == 'before') {
        w.f.retake(front: true);
        await w.f.sendCard(img);
        await w.f.confirmFields({});
      }
    }
  });
  test('Server tra du lieu la: bao loi chung, khong treo', (w) async {
    await w.signUp();
    final f = AppFlow(
      net: _Odd(),
      store: w.store,
      bio: w.bio,
      now: () => w.server.now,
    );
    await f.start();
    await f.login(pin);
    eq(f.msg!.key, 'unknown');
    yes(!f.busy);
  });
  test('Lenh qua 10 phut: tao lai, giu thong tin da nhap', (w) async {
    await w.verified();
    await w.toConfirm(50000);
    w.after(const Duration(minutes: 11));
    w.f.askPin();
    eq(w.f.stack, [Screen.home, Screen.transfer]);
    eq(w.f.msg!.key, 'transfer_expired');
    eq(w.f.amount, 50000);
    eq(w.f.toNumber, '1000000001');
    await w.toConfirm(50000);
    w.f.askPin();
    w.after(const Duration(minutes: 11));
    await w.f.enterPin(pin);
    eq(w.f.stack, [Screen.home, Screen.transfer]);
  });
  test(
    'Loi khi tao lenh: khong co nguoi nhan, chinh minh, thieu tien, han muc',
    (w) async {
      await w.verified();
      final mine = w.f.accounts.first.number;
      for (final (to, n, key) in [
        ('999', 1000, 'recipient_not_found'),
        (mine, 1000, 'same_account'),
        ('1000000001', 3000001, 'insufficient_funds'),
        ('', 1000, 'need_account'),
        ('1000000001', 0, 'need_amount'),
      ]) {
        await w.toConfirm(n, to: to);
        eq(w.f.msg!.key, key);
        eq(w.f.screen, Screen.transfer);
      }
      eq(w.balance, 3000000);
    },
  );
  test('Han muc ngay doi luc 6:30 sang Myanmar (gio UTC)', (w) async {
    await w.verified();
    final s = w.server;
    // Money comes back to the account through a second user.
    final g = AppFlow(
      net: s,
      store: MemoryStore(),
      bio: FakeBio()..has = false,
      now: () => s.now,
    );
    await g.start();
    g.askPhone(Purpose.register);
    await g.sendCode('09773333333');
    await g.enterCode('123456');
    await g.setPin(pin);
    await g.beginKyc(agreed: true);
    await g.sendCard(img);
    await g.sendCard(img);
    await g.confirmFields({});
    await g.scan(grab);
    await g.submitKyc();
    s.review('09773333333', approve: true);
    await g.poll();
    Future<void> pay(AppFlow a, String to, int n) async {
      a.openForm();
      await a.createTransfer(to, n, '');
      a.askPin();
      await a.enterPin(pin);
      if (a.screen == Screen.facePhoto) {
        await a.scan(grab);
      }
      eq(a.screen, Screen.done);
    }

    await pay(g, w.f.accounts.first.number, 3000000);
    await w.f.refresh();
    eq(w.balance, 6000000);
    await pay(w.f, '1000000001', 3000000);
    await w.toConfirm(2500000);
    eq(w.f.msg!.key, 'daily_limit');
    eq(w.f.msg!.args['n'], '2,000,000');
    w.after(const Duration(hours: 19, minutes: 22)); // past midnight UTC
    await w.f.refresh();
    await pay(w.f, '1000000001', 2500000);
  });
  test('Bam hai lan lien tiep: chi gui mot lan', (w) async {
    await w.verified();
    await w.toConfirm(50000);
    w.f.askPin();
    await Future.wait([
      w.f.enterPin(pin),
      w.f.enterPin(pin),
      w.f.enterPin(pin),
    ]);
    eq(w.calls('POST /transfers/${w.f.transfer!.id}/confirm'), 1);
    eq(w.balance, 2950000);
  });

  // The transfer home, the form, chat, templates ---------------------------------------
  test('Go so tai khoan: ten tu hien, dung nguoi, so la va so cua minh', (
    w,
  ) async {
    await w.verified();
    final mine = w.f.myNumber!;
    AppFlow ask(NameFinder? find) => AppFlow(
      net: w.server,
      store: w.store,
      bio: w.bio,
      now: () => w.server.now,
      finder: find,
    );
    final f = w.f = ask(w.server.find);
    await f.start();
    await f.login(pin);
    f.openTransfer();
    eq(f.stack, [Screen.home, Screen.send]);
    f.openForm();
    eq(f.stack, [Screen.home, Screen.send, Screen.transfer]);
    eq(f.look, Look.idle);
    await f.typeNumber('100000000');
    eq(f.look, Look.idle);
    await f.sendForm(1000, '');
    eq(f.screen, Screen.transfer, 'chua du so thi khong di tiep');
    await f.typeNumber('၁၀၀၀၀၀၀၀၀၁');
    eq(f.typed, '1000000001');
    eq(f.look, Look.found);
    eq(f.foundName, 'ဒေါ်အေးအေး');
    yes(f.canSave);
    await f.typeNumber('1000000001999');
    eq(f.typed, '1000000001', 'cat bot so thua');
    await f.typeNumber('1000000009');
    eq(f.look, Look.missing);
    eq(f.foundName, '');
    yes(!f.canSave);
    await f.typeNumber(mine);
    eq(f.look, Look.own);
    // Typed on before the answer came: the old answer must not show under the new number.
    w.server.delay = const Duration(milliseconds: 20);
    final slow = f.typeNumber('1000000001');
    eq(f.look, Look.busy);
    await f.typeNumber('100000000');
    await slow;
    eq(f.look, Look.idle);
    final a = f.typeNumber('1000000001'), b = f.typeNumber('1000000002');
    await Future.wait([a, b]);
    eq(f.foundName, 'ဦးဘမောင်');
    w.server.delay = Duration.zero;
    await f.sendForm(20000, 'Lunch');
    eq(f.transfer!.to, '1000000002');
    eq(f.screen, Screen.confirm);
    f.back();
    eq(f.screen, Screen.transfer);
    eq(f.typed, '1000000002');

    // By phone and by card the order still goes to the account number.
    for (final (by, typed, to) in [
      (SendBy.phone, '09 770 000 001', '1000000001'),
      (SendBy.phone, '+95 9770000003', '1000000003'),
      (SendBy.card, '9500 1000 2000 3002', '1000000002'),
    ]) {
      f.back();
      f.openForm(by: by);
      await f.typeNumber(typed);
      eq(f.look, Look.found, typed);
      await f.sendForm(1000, '');
      eq(f.transfer!.to, to);
      f.back();
    }
    f.back();
    f.openForm(by: SendBy.phone);
    await f.typeNumber('09 779 999 999');
    eq(f.look, Look.missing);
    await f.typeNumber(ph);
    eq(f.look, Look.own);

    // No answer: an account number goes on without a name, a phone number cannot.
    final g = w.f = ask((_, _) async => throw const NetworkError());
    await g.start();
    await g.login(pin);
    g.openForm(to: '1000000001');
    await Future<void>.delayed(Duration.zero);
    eq(g.look, Look.later);
    yes(g.toReady);
    g.back();
    g.openForm(by: SendBy.phone, to: '09770000001');
    await Future<void>.delayed(Duration.zero);
    eq(g.look, Look.failed);
    yes(!g.toReady);
    await g.lookAgain();
    eq(g.look, Look.failed);
  });
  test('Backend chua co tra ten: van chuyen duoc, ten hien o bang kiem tra', (
    w,
  ) async {
    await w.verified();
    w.f.openForm();
    await w.f.typeNumber('1000000001');
    eq(w.f.look, Look.later);
    await w.f.sendForm(1000, '');
    eq(w.f.transfer!.toName, 'ဒေါ်အေးအေး');
    w.f.back();
    await w.f.typeNumber('1000000009');
    eq(w.f.look, Look.later);
    await w.f.sendForm(1000, '');
    eq(w.f.screen, Screen.transfer);
    eq(w.f.look, Look.missing, 'bao ngay canh so tai khoan');
    eq(w.f.msg, null);
    await w.f.typeNumber('1000000001');
    w.f.setSave(true);
    await w.f.sendForm(1000, '');
    w.f.askPin();
    await w.f.enterPin(pin);
    eq(w.f.people.single.label, 'ဒေါ်အေးအေး');
    w.f.openTransfer(to: w.f.people.single);
    eq(w.f.look, Look.found, 'nguoi da luu hien ten ngay');
    yes(!w.f.canSave);
  });
  test('Mau chuyen tien: luu sau khi chuyen, dung lai, xoa, theo dung so', (
    w,
  ) async {
    await w.verified();
    Future<void> pay(int n, String note, {required bool keep}) async {
      w.f.openForm(to: '1000000001', template: keep);
      await w.f.sendForm(n, note);
      w.f.askPin();
      await w.f.enterPin(pin);
      eq(w.f.screen, Screen.done);
    }

    await pay(1000, 'x', keep: false);
    eq(w.f.templates.length, 0);
    await pay(65000, 'Rent', keep: true);
    await pay(65000, 'Rent', keep: true);
    await pay(2000, '', keep: true);
    eq(w.f.templates.map((t) => t.name).toList(), ['ဒေါ်အေးအေး', 'Rent']);
    // Given up before the PIN: nothing is kept.
    w.f.openForm(to: '1000000002', template: true);
    await w.f.sendForm(5000, 'No');
    w.f.back();
    w.f.back();
    eq(w.f.templates.length, 2);
    await w.restart();
    await w.f.login(pin);
    eq(w.f.templates.length, 2, 'con sau khi mo lai app');
    w.f.openTransfer();
    w.f.open(Screen.templates);
    w.f.useTemplate(w.f.templates.last);
    eq(w.f.stack, [
      Screen.home,
      Screen.send,
      Screen.templates,
      Screen.transfer,
    ]);
    eq(w.f.typed, '1000000001');
    eq(w.f.look, Look.found, 'mau nho ten nguoi nhan');
    eq(w.f.amount, 65000);
    eq(w.f.note, 'Rent');
    w.f.back();
    await w.f.removeTemplate(w.f.templates.first);
    eq(w.f.templates.single.name, 'Rent');
    // Somebody else signs in on this phone.
    await w.f.logout();
    w.f.useAnotherNumber();
    w.f.askPhone(Purpose.register);
    await w.f.sendCode('09775555555');
    await w.f.enterCode('123456');
    await w.f.setPin(pin);
    eq(w.f.templates.length, 0);
    eq(await w.store.read('templates'), null);
    eq(Template.read('{"a":1}').length, 0);
    eq(Template.read('[{"name":1}]').length, 0);
  });
  test(
    'Chat tung nguoi: dung giao dich, chuyen tiep, het han thi ve lai chat',
    (w) async {
      await w.verified();
      await w.f.addPerson('1000000001', 'Aye Aye');
      await w.f.addPerson('1000000002', 'U Ba');
      for (final (to, n) in [
        ('1000000001', 1000),
        ('1000000002', 2000),
        ('1000000001', 3000),
      ]) {
        await w.toConfirm(n, to: to);
        w.f.askPin();
        await w.f.enterPin(pin);
      }
      w.server.deposit(ph, 500, 'ဒေါ်အေးအေး', 'Change');
      final aye = w.f.people.firstWhere((p) => p.number == '1000000001');
      w.f.openTransfer();
      await w.f.openChat(aye);
      eq(w.f.stack, [Screen.home, Screen.send, Screen.chat]);
      eq(w.f.chat.map((t) => t.amount).toList(), [500, 3000, 1000]);
      yes(!w.f.chatMixed);
      await w.f.createTransfer(aye.number, 4000, 'Tea');
      eq(w.f.stack.last, Screen.confirm);
      w.after(const Duration(minutes: 11));
      w.f.askPin();
      eq(w.f.stack, [Screen.home, Screen.send, Screen.chat]);
      eq(w.f.msg!.key, 'transfer_expired');
      await w.f.createTransfer(aye.number, 9000000, '');
      eq(w.f.screen, Screen.chat);
      eq(w.f.msg!.key, 'insufficient_funds');
      w.f.openForm(to: aye.number, amount: 4000, note: 'Tea');
      eq(w.f.stack, [Screen.home, Screen.send, Screen.chat, Screen.transfer]);
      w.f.back();
      await w.f.createTransfer(aye.number, 4000, 'Tea');
      w.f.askPin();
      await w.f.enterPin(pin);
      eq(w.f.lastWith(aye)!.amount, 4000);
      eq(w.f.findPeople('aye').single.label, 'Aye Aye');
      eq(w.f.findPeople('1000000002').single.label, 'U Ba');
      eq(w.f.findPeople(' ').length, 2);
      eq(w.f.findPeople('zzz').length, 0);
    },
  );
  test('QR trong anh: ma tot, ma cua minh, khong co ma, chua dang nhap', (
    w,
  ) async {
    await w.verified();
    final mine = w.f.myNumber!;
    await w.f.showPhoto('a.jpg', [qrFor('1000000001')]);
    eq(w.f.screen, Screen.home, 'chi nhan anh tu man quet');
    w.f.openQr(mine: false);
    await w.f.showPhoto('a.jpg', []);
    eq(w.f.stack, [Screen.home, Screen.qr, Screen.qrPhoto]);
    eq(w.f.photoTo, null);
    eq(w.f.photoBad, 'photo_none');
    w.f.usePhoto();
    eq(w.f.screen, Screen.qrPhoto);
    await w.f.showPhoto('b.jpg', ['https://a.b', qrFor(mine)]);
    eq(w.f.photoBad, 'same_account');
    await w.f.showPhoto('c.jpg', ['x', qrFor('1000000002')]);
    eq(w.f.photoTo, '1000000002');
    eq(w.f.stack, [Screen.home, Screen.qr, Screen.qrPhoto]);
    w.f.back();
    eq(w.f.screen, Screen.qr);
    await w.f.showPhoto('c.jpg', [qrFor('1000000002')]);
    w.f.usePhoto();
    eq(w.f.stack, [Screen.home, Screen.transfer]);
    eq(w.f.typed, '1000000002');
    await w.restart();
    w.f.openQr(mine: false);
    await w.f.showPhoto('c.jpg', [qrFor('1000000002')]);
    eq(w.f.photoName, null, 'chua dang nhap thi khong lo ten');
    w.f.usePhoto();
    eq(w.f.stack, [Screen.login]);
    await w.f.login(pin);
    eq(w.f.stack, [Screen.home, Screen.transfer]);
    eq(w.f.typed, '1000000002');
  });
  test('Doc tin nhan dan vao: so tai khoan va so tien', (w) async {
    for (final (s, number, amount) in [
      ('Rent, acc 1000000001, 650,000 kyat', '1000000001', 650000),
      ('1000000001', '1000000001', 0),
      ('1000 000 001', '1000000001', 0),
      ('1000-000-001 / 20000', '1000000001', 20000),
      ('send 50k to 1000000002 today', '1000000002', 50000),
      ('1.5 lakh 1000000002', '1000000002', 150000),
      ('အကောင့် ၁၀၀၀၀၀၀၀၀၁ ငွေ ၆၅၀,၀၀၀ ကျပ်', '1000000001', 650000),
      ('၃ သိန်း 1000000001', '1000000001', 300000),
      (
        'call 09771234567, acc 2352990460 amount 30000 MMK',
        '2352990460',
        30000,
      ),
      ('21/12/2026 10:15 acc 1000000001 sum 85000', '1000000001', 85000),
      ('invoice 777777 acc 1000000001 pay 5,000 Ks', '1000000001', 5000),
      ('1000000001 650 000', '1000000001', 650000),
    ]) {
      final m = readMessage(s);
      eq(m?.number, number, s);
      eq(m?.amount, amount, s);
    }
    for (final s in [
      '',
      'Aye',
      '09771234567',
      '0977123456',
      '12345678901',
      '650,000',
    ]) {
      eq(readMessage(s), null, s);
    }
  });
  test('So tien bang chu, ngay, so the, so dien thoai', (w) async {
    for (final (n, en, my) in [
      (650000, 'Six hundred fifty thousand kyat', '6 သိန်း 5 သောင်း ကျပ်'),
      (20000, 'Twenty thousand kyat', '2 သောင်း ကျပ်'),
      (1000001, 'One million one kyat', '10 သိန်း 1 ကျပ်'),
      (
        3145999,
        'Three million one hundred forty-five thousand nine hundred ninety-nine kyat',
        '31 သိန်း 4 သောင်း 5 ထောင် 9 ရာ 99 ကျပ်',
      ),
      (15, 'Fifteen kyat', '15 ကျပ်'),
      (0, '', ''),
    ]) {
      eq(amountWords('en', n), en);
      eq(amountWords('my', n), my);
    }
    final t = DateTime.utc(2026, 12, 21, 18);
    eq(
      dayText('en', t, DateTime.utc(2026, 12, 22, 3)),
      null,
      'cung ngay o Myanmar',
    );
    eq(dayText('en', t, DateTime.utc(2026, 12, 23, 3)), '22 Dec');
    eq(dayText('en', t, DateTime.utc(2027, 1, 2)), '22 Dec 2026');
    eq(dayText('my', t, DateTime.utc(2026, 12, 23, 3)), '22 ဒီဇင်ဘာ');
    eq(prettyCard('9500100020003001'), '9500 1000 2000 3001');
    eq(prettyCard('95001'), '9500 1');
    eq(prettyTyped('09770000001'), '09 770 000 001');
    eq(prettyTyped('0977'), '09 77');
    eq(prettyTyped('959770000001'), '959 770 000 001');
    eq(prettyTyped(''), '');
  });

  // People, statement ---------------------------------------------------------------
  test('Luu nguoi nhan khi chuyen, chon lai, luu trung thi doi ten, xoa', (
    w,
  ) async {
    await w.verified();
    await w.toConfirm(1000);
    w.f.setSave(true, 'Aye');
    w.f.askPin();
    await w.f.enterPin(pin);
    eq(w.f.people.single.label, 'Aye');
    w.f.openTransfer(to: w.f.people.single);
    eq(w.f.typed, '1000000001');
    yes(!w.f.canSave);
    await w.f.addPerson('1000000001', 'Aye Aye');
    eq(w.f.people.length, 1);
    eq(w.f.people.single.nickname, 'Aye Aye');
    await w.f.addPerson('1000000002', '');
    eq(w.f.people.first.label, 'ဦးဘမောင်');
    await w.f.addPerson('555', 'x');
    eq(w.f.msg!.key, 'recipient_not_found');
    await w.f.removePerson(w.f.people.first);
    eq(w.f.people.length, 1);
  });
  test('Luu nguoi nhan loi mang: tien van chuyen xong', (w) async {
    await w.verified();
    await w.toConfirm(1000);
    w.f.setSave(true, 'Aye');
    w.f.askPin();
    w.server.outages.addAll(['ok', 'before']);
    await w.f.enterPin(pin);
    eq(w.f.screen, Screen.done);
    eq(w.f.msg!.key, 'not_saved');
    eq(w.balance, 2999000);
  });
  test('Sao ke: loc thang, chieu tien, tong dung, hon 100 dong', (w) async {
    await w.verified();
    for (var i = 0; i < 120; i++) {
      await w.toConfirm(100);
      w.f.askPin();
      await w.f.enterPin(pin);
    }
    await w.f.tab(Screen.statement);
    eq(w.f.statement.length, 121);
    eq(w.f.statementOut, 12000);
    eq(w.f.statementIn, 3000000);
    await w.f.showDirection('out');
    eq(w.f.statement.length, 120);
    await w.f.showDirection(null);
    await w.f.showPeriod(Period.lastMonth);
    eq(w.f.statement.length, 0);
    w.after(const Duration(days: 20)); // into January
    await w.f.showPeriod(Period.lastMonth);
    eq(w.f.statement.length, 121);
    await w.f.showPeriod(Period.thisMonth);
    eq(w.f.statement.length, 0);
    eq(w.f.stack, [Screen.home, Screen.statement]);
  });

  // Profile ---------------------------------------------------------------------------
  test(
    'Doi PIN: sai PIN cu, dung PIN cu, may khac bi dang xuat, may nay thi khong',
    (w) async {
      await w.verified();
      final g = await w.otherPhone();
      await g.loginAs(ph, pin);
      await w.f.tab(Screen.profile);
      w.f.open(Screen.changePin);
      await w.f.changePin('000000', pin2);
      eq(w.f.msg!.key, 'wrong_pin');
      eq(w.f.screen, Screen.changePin);
      await w.f.changePin(pin, pin2);
      eq(w.f.screen, Screen.profile);
      await w.f.refresh();
      eq(w.f.screen, Screen.profile);
      await g.refresh();
      eq(g.stack, [Screen.login]);
    },
  );
  test('Doi so: OTP so moi, quet mat, dang nhap bang so moi', (w) async {
    await w.verified();
    await w.f.tab(Screen.profile);
    w.f.openChangePhone();
    await w.f.sendCode('09779999999', pin: '000000');
    eq(w.f.msg!.key, 'wrong_pin');
    await w.f.sendCode('09779999999', pin: pin);
    eq(w.f.screen, Screen.otp);
    yes(w.f.otp!.faceRequired);
    await w.f.enterCode('111111');
    eq(w.f.screen, Screen.facePhoto, 'ma duoc kiem cung luc voi khuon mat');
    await w.f.scan(grab);
    eq(w.f.screen, Screen.otp);
    eq(w.f.msg!.key, 'otp_wrong');
    await w.f.enterCode('123456');
    w.server.faceProblems.add('not_verified');
    await w.f.scan(grab);
    eq(w.f.screen, Screen.facePhoto, 'OTP van dung duoc');
    await w.f.scan(grab);
    eq(w.f.stack, [Screen.home, Screen.profile]);
    eq(w.f.phone, '+959779999999');
    await w.f.logout();
    await w.f.login(pin);
    eq(w.f.screen, Screen.home);
  });
  test(
    'Doi so xong moi mat cau tra loi: app biet da doi, dang nhap bang so moi',
    (w) async {
      await w.verified();
      for (final to in ['09779999999', '09778888888']) {
        await w.f.tab(Screen.profile);
        w.f.openChangePhone();
        await w.f.sendCode(to, pin: pin);
        await w.f.enterCode('123456');
        w.loseFace();
        if (to.endsWith('8'))
          w.server.outages.add('before'); // the question after it is lost too
        await w.f.scan(grab);
        if (to.endsWith('8')) {
          eq(w.f.msg!.key, 'net');
          await w.f.refresh();
        } else {
          eq(w.f.msg!.key, 'phone_changed');
        }
        eq(w.f.phone, normalizePhone(to));
        eq(w.store.data['phone'], normalizePhone(to));
      }
    },
  );
  test('Doi sang so da co nguoi dung: bao, o lai man', (w) async {
    await w.verified();
    w.f.openChangePhone();
    await w.f.sendCode(ph, pin: pin);
    eq(w.f.msg!.key, 'phone_registered');
    eq(w.f.screen, Screen.changePhone);
  });
  test('Dang xuat moi may', (w) async {
    await w.verified();
    final g = await w.otherPhone();
    await g.loginAs(ph, pin);
    await w.f.logout(everywhere: true);
    eq(w.f.stack, [Screen.login]);
    await g.refresh();
    eq(g.stack, [Screen.login]);
  });
  test('Dang xuat moi may ma mat mang: khong gia vo da xong', (w) async {
    await w.verified();
    w.server.outages.add('before');
    await w.f.logout(everywhere: true);
    eq(w.f.msg!.key, 'net');
    eq(w.f.stack, [Screen.home]);
  });

  test('Quen PIN o man khoa: dong du lieu cu, dat PIN moi roi vao', (w) async {
    await w.verified();
    w.f.paused();
    w.after(const Duration(minutes: 6));
    await w.f.resumed();
    yes(w.f.locked);
    w.f.askPhone(Purpose.reset);
    yes(!w.f.locked);
    eq(w.f.me, null);
    eq(w.f.stack, [Screen.login, Screen.phone]);
    await w.f.sendCode(ph);
    await w.f.enterCode('123456');
    await w.f.scan(grab);
    await w.f.setPin(pin2);
    eq(w.f.screen, Screen.home);
  });
  test(
    'Thong bao: dem tin moi, xem roi thi het, nho qua lan mo app, khong lan sang so khac',
    (w) async {
      await w.verified();
      eq(w.f.unseen, 1, 'tien mo tai khoan');
      await w.f.openNotices();
      eq(w.f.stack, [Screen.home, Screen.notices]);
      eq(w.f.newNotices, 1);
      eq(w.f.unseen, 0);
      w.f.back();
      w.server.deposit(ph, 5000, 'A', '');
      w.server.deposit(ph, 6000, 'B', '');
      await w.f.refresh();
      eq(w.f.unseen, 2);
      await w.restart();
      await w.f.login(pin);
      eq(w.f.unseen, 2, 'mo lai app van nho');
      await w.f.openNotices();
      w.server.deposit(ph, 7000, 'C', '');
      await w.f.refreshNotices();
      eq(w.f.newNotices, 1);
      eq(w.f.unseen, 0);
      for (var i = 0; i < 30; i++) {
        w.server.deposit(ph, 100, 'D', '');
      }
      await w.f.refresh();
      eq(w.f.unseen, 20, 'qua 20 giao dich thi dem toi 20');
      await w.f.logout();
      w.f.askPhone(Purpose.register);
      await w.f.sendCode('09772222222');
      await w.f.enterCode('123456');
      await w.f.setPin(pin2);
      eq(w.f.unseen, 0);
      eq(w.store.data['seen'], null);
    },
  );
  test('Du lieu mau: du 7 ngay chi tieu, so khop', (w) async {
    w.bio.has = false;
    await w.f.start();
    await seedDemo(w.f, w.server);
    eq(w.f.stack, [Screen.home]);
    eq(w.f.weekDays, [85000, 140000, 60000, 230000, 120000, 95000, 175000]);
    eq(w.f.weekOut, 905000);
    eq(w.balance, 3000000 + 850000 + 25000 - 905000);
    eq(w.f.people.length, 4);
    eq(w.f.templates.length, 4);
    for (final p in w.f.people) {
      yes(w.f.lastWith(p) != null, p.label);
    }
    final v = World();
    await v.f.start();
    v.server.autoApprove = Duration.zero;
    await seedDemo(v.f, v.server, upTo: 'waiting');
    eq(v.f.screen, Screen.waiting);
    yes(!v.f.checking);
    v.after(const Duration(minutes: 1));
    await v.f.poll();
    eq(v.f.screen, Screen.waiting, 'ho so mau cho nhan vien');
    eq(v.server.autoApprove, Duration.zero);
  });
  test('QR: dung chuan', (w) async {
    // The published example of version 1-M: the error words of "01234567" are not for byte mode, so the
    // full check against another decoder is in web_demo/qr_check.py. Here: size, finders, quiet facts.
    for (final n in [1, 14, 15, 26, 27, 42, 43, 62, 63, 84, 85, 106]) {
      final q = qrCode('x' * n);
      yes(q.every((r) => r.length == q.length));
      eq((q.length - 17) % 4, 0);
      for (final (r, c) in [(0, 0), (0, q.length - 7), (q.length - 7, 0)]) {
        yes(q[r][c] && !q[r + 1][c + 1] && q[r + 3][c + 3]);
      }
      yes(q[q.length - 8][8]);
    }
    eq(qrCode('x' * 14).length, 21);
    eq(qrCode('x' * 15).length, 25);
    eq(qrCode(qrFor('1234567890')).length, 29);
    try {
      qrCode('x' * 107);
      yes(false);
    } on ArgumentError {
      yes(true);
    }
  });
  test('Cac buoc quet mat: nhin thang truoc, roi tung dong tac', (w) async {
    final s = scanSteps(['turn_left', 'move_closer']);
    eq(s, ['straight', 'turn_left', 'move_closer']);
    for (final k in s) {
      yes(text('my', k) != k && text('en', k) != k, k);
    }
  });
  test('Quet mat truot: co goi y, chup lai the duoc ca hai mat', (w) async {
    await w.toFace();
    w.server.faceProblems.add('not_verified');
    await w.f.scan(grab);
    eq(w.f.msg!.key, 'p_not_verified');
    final say = msgText('en', w.f.msg!);
    yes(
      say.contains('Use your own card, face the light') &&
          say.endsWith('2 tries left.'),
      say,
    );
    w.f.retakeCard();
    eq(w.f.stack, [Screen.consent, Screen.cardFront]);
    eq(w.f.msg, null);
    await w.f.sendCard(img);
    eq(w.f.screen, Screen.cardBack);
    await w.f.sendCard(img);
    eq(w.f.screen, Screen.review);
    await w.f.confirmFields({});
    await w.f.scan(grab);
    eq(w.f.screen, Screen.ready);
    w.f.retakeCard();
    eq(w.f.screen, Screen.ready, 'chi dung o man quet mat');
  });
  test('So luot: 1 try, 2 tries', (w) async {
    String en(String k, int n) => text('en', k, {'n': n});
    for (final k in [
      'wrong_pin',
      'otp_wrong',
      'p_not_verified',
      'p_not_owner',
    ]) {
      yes(en(k, 1).endsWith(' 1 try left.'), en(k, 1));
      yes(en(k, 2).endsWith(' 2 tries left.'), en(k, 2));
      yes(en(k, 0).endsWith(' 0 tries left.'), en(k, 0));
      yes(text('my', k, {'n': 1}).contains('1 ကြိမ်'), k);
    }
  });

  // Text ----------------------------------------------------------------------------------
  test('Moi khoa chu trong code deu co ca hai ngon ngu', (w) async {
    final keys = textKeys.toSet();
    final src = File('lib/src/flow.dart').readAsStringSync();
    for (final m in RegExp(r"Msg\('([a-zA-Z_]+)'").allMatches(src)) {
      yes(keys.contains(m[1]), 'thieu ${m[1]}');
    }
    for (final k in [
      ...kycFieldOrder,
      for (final p in [
        'blurry',
        'glare',
        'not_a_card',
        'wrong_side',
        'no_portrait',
        'no_face',
        'multiple_faces',
        'face_too_small',
        'not_facing_camera',
        'not_verified',
      ])
        'p_$p',
    ]) {
      yes(keys.contains(k), 'thieu $k');
    }
    for (final k in keys) {
      final holes = RegExp(r'\{\w+\}');
      final a = holes.allMatches(text('en', k)).map((m) => m[0]).toSet(),
          b = holes.allMatches(text('my', k)).map((m) => m[0]).toSet();
      yes(a.length == b.length && a.containsAll(b), 'cho trong khac nhau o $k');
    }
  });

  // Anything goes ---------------------------------------------------------------------------
  test(
    'Bam ngau nhien 40.000 thao tac: khong treo, khong mat tien, khong sai luong',
    (w0) async {
      var steps = 0, sent = 0;
      final seen = <Screen>{};
      for (
        var seed = 0;
        seed < (int.tryParse(Platform.environment["SEEDS"] ?? "") ?? 80);
        seed++
      ) {
        final r = Random(seed), w = World();
        T pick<T>(List<T> l) => l[r.nextInt(l.length)];
        if (seed.isOdd) w.server.autoApprove = const Duration(seconds: 3);
        w.names = seed % 4 < 2;
        await w.restart();
        for (var i = 0; i < 500; i++, steps++) {
          final f = w.f;
          if (r.nextInt(25) == 0)
            w.server.outages.add(pick(['before', 'after', 'gateway']));
          if (r.nextInt(30) == 0)
            w.server.faceProblems.add(pick(['no_face', 'not_verified']));
          if (r.nextInt(30) == 0) w.server.docProblems.add('blurry');
          if (r.nextInt(12) == 0)
            w.after(Duration(seconds: pick([5, 65, 130, 660, 1000, 1900])));
          if (r.nextInt(20) == 0) {
            final wait = w.server.waitingPhone();
            if (wait != null) w.server.review(wait, approve: r.nextInt(4) > 0);
          }
          final p = r.nextInt(12) == 0 ? '000000' : pin;
          final code = r.nextInt(10) == 0 ? '111111' : '123456';
          final screen = f.screen;
          seen.add(screen);
          // Somebody at the camera: slow, off, gone in the middle, or everything as it should be.
          Future<void> scan() async {
            if (f.canResend && r.nextInt(5) > 0) return f.sendFace();
            w.server.stepAsks = pick([1, 1, 2, 5]);
            if (r.nextInt(6) == 0) w.server.stepHints.add('wrong_way');
            if (r.nextInt(6) == 0)
              w.server.stepErrors.add(
                pick([
                  'bad_step', 'rate_limited', 'invalid_image', //
                  'engine_unavailable', 'challenge_invalid',
                ]),
              );
            await f.scan(() async {
              switch (r.nextInt(120)) {
                case 0:
                  f.back();
                case 1:
                  f.paused();
                  w.after(const Duration(minutes: 6));
                  await f.resumed();
                case 2:
                  f.stopScan('cam_error');
                case 3:
                  return null;
                case 4:
                  w.after(Duration(seconds: pick([1, 30, 110, 130])));
                case 5:
                  w.server.outages.addAll(List.filled(7, 'before'));
              }
              return img;
            });
            w.server.stepHints.clear();
            w.server.stepErrors.clear();
          }

          if (r.nextInt(150) == 0) w.server.termsVersion = 'v$i';
          if (f.locked) {
            await f.login(p);
          } else if (r.nextInt(18) == 0) {
            f.back();
          } else if (r.nextInt(60) == 0) {
            await w.restart();
          } else if (r.nextInt(40) == 0) {
            f.paused();
            w.after(const Duration(minutes: 6));
            await f.resumed();
          } else {
            switch (screen) {
              case Screen.welcome:
                f.askPhone(
                  pick([Purpose.register, Purpose.register, Purpose.reset]),
                );
              case Screen.phone:
                await f.sendCode(ph);
              case Screen.otp:
                r.nextInt(6) == 0 ? await f.resend() : await f.enterCode(code);
              case Screen.newPin:
                await f.setPin(pin);
              case Screen.login:
                switch (r.nextInt(16)) {
                  case 0:
                    f.askPhone(Purpose.reset);
                  case 1:
                    f.openQr(mine: r.nextBool());
                  case 2:
                    f.transferAfterSignIn();
                  case 3:
                    await f.unlockWithBio();
                  default:
                    await f.login(p);
                }
              case Screen.qrMine:
                r.nextBool() ? f.back() : f.openQr(mine: false);
              case Screen.qrPhoto:
                switch (r.nextInt(4)) {
                  case 0:
                    f.back();
                  case 1:
                    await f.showPhoto('$i.jpg', [
                      if (r.nextBool()) qrFor('1000000002'),
                    ]);
                  default:
                    f.usePhoto();
                }
              case Screen.qr:
                switch (r.nextInt(5)) {
                  case 0:
                    f.back();
                  case 1:
                    f.openQr(mine: true);
                  case 4:
                    await f.showPhoto('$i.jpg', [
                      pick([
                        'x',
                        qrFor('1000000001'),
                        qrFor(f.myNumber ?? '9'),
                      ]),
                    ]);
                  default:
                    if (!f.scanned(
                      qrFor(
                        pick(['1000000001', '1000000002', f.myNumber ?? '9']),
                      ),
                    ))
                      f.back();
                }
              case Screen.offerBio:
                await f.answerBio(r.nextBool());
              case Screen.home:
                switch (r.nextInt(11)) {
                  case 10:
                    f.openQr(mine: r.nextBool());
                  case 9:
                    await f.openNotices();
                  case 0:
                    await f.tab(Screen.statement);
                  case 1:
                    await f.tab(Screen.people);
                  case 2:
                    await f.tab(Screen.profile);
                  case 3:
                    await f.refresh();
                  case 4:
                    if (f.people.isNotEmpty) f.openTransfer(to: f.people.first);
                  default:
                    f.openTransfer();
                }
              case Screen.consent:
                switch (r.nextInt(12)) {
                  case 0:
                    await f.logout();
                  case 1:
                    await f.beginKyc(agreed: true);
                  case 2:
                    await f.beginKyc();
                  case 3:
                    await f.setLang(pick(['en', 'my']));
                  case 4:
                    await f.loadTerms(again: true);
                  default:
                    f.canResume
                        ? await f.openKyc()
                        : await f.beginKyc(agreed: true);
                }
              case Screen.cardFront || Screen.cardBack:
                await f.sendCard(img);
              case Screen.review:
                await f.confirmFields(
                  r.nextBool() ? {} : {'height': '5 ft ${r.nextInt(12)}'},
                );
              case Screen.face:
                r.nextInt(12) == 0 ? f.retakeCard() : await scan();
              case Screen.ready:
                r.nextInt(8) == 0
                    ? f.retake(front: r.nextBool())
                    : await f.submitKyc();
              case Screen.waiting:
                if (r.nextInt(12) == 0) {
                  await f.logout();
                } else if (f.shouldPoll) {
                  await f.poll();
                } else {
                  await f.openKyc();
                }
              case Screen.send:
                switch (r.nextInt(8)) {
                  case 0:
                    f.back();
                  case 1:
                    f.openQr(mine: r.nextBool());
                  case 2:
                    f.open(Screen.templates);
                  case 3:
                    await f.tab(Screen.people);
                  case 4 || 5:
                    if (f.people.isNotEmpty) await f.openChat(pick(f.people));
                  default:
                    f.openForm(
                      by: pick(SendBy.values),
                      template: r.nextInt(3) == 0,
                    );
                }
              case Screen.templates:
                switch (r.nextInt(4)) {
                  case 0:
                    f.back();
                  case 1:
                    if (f.templates.isNotEmpty)
                      await f.removeTemplate(f.templates.first);
                  default:
                    f.templates.isEmpty
                        ? f.openForm(template: true)
                        : f.useTemplate(pick(f.templates));
                }
              case Screen.chat:
                switch (r.nextInt(6)) {
                  case 0:
                    f.back();
                  case 1:
                    f.openForm(to: f.chatWith!.number, amount: 100);
                  case 2:
                    await f.loadChat();
                  default:
                    await f.createTransfer(
                      f.chatWith!.number,
                      pick([100, 20000, 600000, 9000000]),
                      '',
                    );
                }
              case Screen.transfer:
                switch (r.nextInt(12)) {
                  case 0:
                    f.back();
                  case 1:
                    f.setTemplate(!f.asTemplate);
                  case 2:
                    f.setSave(!f.save);
                  default:
                    // Sometimes the typing goes on before the name is there.
                    final first = f.typeNumber(
                      pick(['1000000001', '09770000002', '9500100020003003']),
                    );
                    if (r.nextInt(4) == 0) await f.typeNumber('12');
                    await first;
                    if (r.nextInt(4) == 0) {
                      await f.typeNumber(
                        pick(['1000000002', '1000000009', f.myNumber ?? '']),
                      );
                    }
                    await f.sendForm(
                      pick([100, 20000, 499999, 500000, 900000, 9000000]),
                      pick(['', 'x']),
                    );
                }
              case Screen.confirm:
                if (f.unsure) {
                  await f.checkTransfer();
                } else {
                  f.askPin();
                }
              case Screen.pin:
                await f.enterPin(p);
              case Screen.facePhoto:
                await scan();
              case Screen.done:
                await f.tab(Screen.home);
              case Screen.people:
                if (r.nextBool())
                  await f.addPerson(pick(['1000000001', '1000000002']), 'n');
                if (f.people.isNotEmpty && r.nextInt(3) == 0)
                  await f.removePerson(f.people.first);
                await f.tab(Screen.home);
              case Screen.statement:
                await f.showPeriod(pick(Period.values));
                await f.tab(Screen.home);
              case Screen.profile:
                switch (r.nextInt(6)) {
                  case 5:
                    f.open(Screen.details);
                  case 0:
                    f.open(Screen.changePin);
                  case 1:
                    f.openChangePhone();
                  case 2:
                    await f.logout(everywhere: r.nextBool());
                  case 3:
                    await f.toggleBio();
                  default:
                    await f.tab(Screen.home);
                }
              case Screen.details:
                r.nextBool() ? f.back() : await f.tab(Screen.profile);
              case Screen.notices:
                switch (r.nextInt(3)) {
                  case 0:
                    await f.refreshNotices();
                  case 2:
                    f.back();
                  default:
                    await f.tab(Screen.home);
                }
              case Screen.changePin:
                await f.changePin(p, pin);
              case Screen.changePhone:
                await f.sendCode('09779999999', pin: p);
              case Screen.splash || Screen.blocked:
                throw 'khong the o man $screen';
            }
          }
          await Future<void>.delayed(Duration.zero); // a name still on its way
          // What must always hold.
          final g = w.f;
          final where =
              'seed $seed buoc $i tu $screen den ${g.stack} ${g.msg?.key} ${g.msg?.args}';
          yes(
            !g.busy && !g.scanning && !g.termsLoading && !g.judging,
            'treo: $where',
          );
          if (g.challenge != null)
            yes(
              g.canResend && g.screen == Screen.face,
              'con thu thach: $where',
            );
          if (g.screen == Screen.consent && !g.canResume)
            yes(g.terms != null || g.msg != null, 'khong co noi dung: $where');
          yes(w.bugs.isEmpty, 'loi code: $where ${w.bugs.firstOrNull}');
          yes(
            g.stack.isNotEmpty && g.stack.toSet().length == g.stack.length,
            'man lap lai: $where',
          );
          yes(
            g.msg?.key != 'unknown',
            'loi la: $where ${w.server.log.lastOrNull}',
          );
          if (g.stack.first == Screen.home) {
            yes(g.approved, 'chua duyet ma vao duoc: $where');
          } else {
            yes(
              !g.stack.any(
                const [
                  Screen.home,
                  Screen.statement,
                  Screen.send,
                  Screen.chat,
                  Screen.templates,
                  Screen.transfer,
                  Screen.confirm,
                  Screen.pin,
                  Screen.done,
                  Screen.people,
                  Screen.profile,
                  Screen.details,
                  Screen.notices,
                  Screen.changePin,
                  Screen.changePhone,
                ].contains,
              ),
              'man ben trong nam ngoai trang chu: $where',
            );
          }
          if (g.screen == Screen.confirm || g.screen == Screen.pin)
            yes(g.transfer != null, where);
          if (g.stack.contains(Screen.chat)) yes(g.chatWith != null, where);
          if (g.screen == Screen.transfer) {
            yes(g.look != Look.busy, 'tra ten khong dut: $where');
            yes((g.look == Look.found) == g.foundName.isNotEmpty, where);
          }
          if (g.stack.contains(Screen.confirm)) {
            final at = g.stack[g.stack.indexOf(Screen.confirm) - 1];
            yes(at == Screen.transfer || at == Screen.chat, where);
          }
          if (g.screen == Screen.otp) yes(g.otp != null, where);
          if (const [Screen.welcome, Screen.login].contains(g.stack.first))
            yes(g.me == null, 'con du lieu cu: $where');
        }
        // Every confirmation that went through is in the statement, once.
        final f = w.f;
        if (f.accounts.isNotEmpty && f.api.hasTokens) {
          w.server.outages.clear();
          try {
            final got = await f.api.accounts();
            yes(
              got.isNotEmpty,
              'seed $seed: app dang giu tai khoan ma server khong co, man ${f.stack}, so ${f.phone}, me ${f.me?.phone} ${f.me?.kyc}, msg ${f.msg?.key}; ${w.server.log.reversed.take(14).toList().reversed.join(' > ')}',
            );
            final a = got.first;
            final rows = await f.api.transactions(a.id, limit: 100);
            final out = rows
                .where((t) => !t.isIn)
                .fold(0, (n, t) => n + t.amount);
            eq(a.balance, 3000000 - out, 'so du lech seed $seed');
            sent += rows.where((t) => !t.isIn).length;
          } on ApiError catch (e) {
            eq(e.code, 'invalid_token');
          }
        }
      }
      stdout.writeln(
        '      $steps thao tac, $sent lan chuyen tien, qua ${seen.length} man: con thieu ${Screen.values.where((s) => !seen.contains(s)).map((s) => s.name).toList()}',
      );
    },
  );

  var bad = 0;
  for (final (name, body) in _tests) {
    try {
      final w = World();
      await body(w);
      if (w.bugs.isNotEmpty) throw w.bugs.first;
      stdout.writeln('  OK  $name');
    } on Object catch (e, s) {
      bad++;
      stdout.writeln(
        '  SAI $name\n      $e\n      ${'$s'.split('\n').where((l) => l.contains('/core/') || l.contains('bank_core')).take(4).join('\n      ')}',
      );
    }
  }
  stdout.writeln(
    '\n${_tests.length - bad}/${_tests.length} bai dat, $checks phep kiem',
  );
  exitCode = bad == 0 ? 0 : 1;
}

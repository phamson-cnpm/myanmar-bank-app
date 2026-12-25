import 'dart:math';

import 'format.dart';
import 'models.dart' show Found, SendBy;
import 'net.dart';

/// Plays the backend by the rules of the integration guide of 23 Dec 2026 (27 pages).
/// Used by the tests, and by the demo mode of the app.
class MockServer implements Transport {
  MockServer({
    DateTime Function()? clock,
    this.delay = Duration.zero,
    this.autoApprove,
  }) : _clock = clock ?? DateTime.now {
    for (final (i, name) in const [
      'ဒေါ်အေးအေး',
      'ဦးဘမောင်',
      'မစုစု',
      'ကိုမင်းသူ',
    ].indexed) {
      final n = '100000000${i + 1}';
      _bankAccounts[n] = _Acc('acc_shop${i + 1}', n, name, 0, null);
    }
  }

  /// Names by account, phone or card number. The real backend cannot do this yet, so only the demo uses it.
  /// Phones are 0977000000N and cards 950010002000300N, for the made-up accounts 100000000N.
  Future<Found?> find(SendBy by, String value) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final phone = normalizePhone(value);
    bool same(_Acc a) => switch (by) {
      SendBy.account => a.number == value,
      SendBy.phone =>
        phone != null &&
            phone ==
                (a.owner?.phone ??
                    '+95977000000${a.number.substring(accountDigits - 1)}'),
      SendBy.card =>
        a.owner == null &&
            value == '950010002000300${a.number.substring(accountDigits - 1)}',
    };
    final a = _bankAccounts.values.where(same).firstOrNull;
    return a == null ? null : (number: a.number, name: a.holder);
  }

  final DateTime Function() _clock;
  Duration delay;

  /// How long after sending a clean request is approved by itself, as most banks do. Null: only [review] decides,
  /// which is how the real backend works today.
  Duration? autoApprove;
  Duration _skew = Duration.zero;
  DateTime get now => _clock().add(_skew).toUtc();

  /// Test and demo levers.
  void advance(Duration d) => _skew += d;
  final docProblems = <String>[];
  final faceProblems = <String>[];

  /// Answers to give before a step of the face scan is done, such as `wrong_way`.
  final stepHints = <String>[];

  /// What `/v1/face/step` finds wrong when it is asked again about a step that it has already seen done.
  final stepSlips = <String>[];

  /// Whether it refuses to look again at a step that it has already seen done. The guide does not say.
  bool stepOnce = false;

  /// Errors to answer with first, such as `bad_step`.
  final stepErrors = <String>[];

  /// How often a step is asked about until it is done, as a person needs a moment to turn.
  int stepAsks = 1;

  /// What to do in the face scan of a large transfer. Null: three random moves, as in the guide. Banks ask for less
  /// here than when an account is opened: empty is only looking at the camera.
  List<String>? payMoves;

  /// The text to agree to before the check. With another version everybody has to agree again.
  String termsVersion = '2026-12-23';
  bool termsNeeded = true;

  /// `before`: the request never arrives. `after`: it is handled, but the answer is lost.
  /// `gateway`: handled as well, but a proxy answers 502.
  final outages = <String>[];
  final log = <String>[];

  final _rnd = Random(7);
  final _users = <String, _User>{};
  final _access = <String, _Token>{}, _refresh = <String, _Token>{};
  final _otps = <String, _Otp>{};
  final _tickets = <String, _Ticket>{};
  final _sessions = <String, _Session>{};
  final _challenges = <String, _Challenge>{};
  final _transfers = <String, _Transfer>{};
  final _bankAccounts = <String, _Acc>{};
  final _forgotCount = <String, int>{};

  String _id(String p) =>
      '${p}_${List.generate(20, (_) => _rnd.nextInt(16).toRadixString(16)).join()}';
  Never _fail(int s, String c, [Json d = const {}]) => throw ApiError(s, c, d);
  static String _iso(DateTime t) =>
      '${t.toUtc().toIso8601String().split('.').first}Z';

  @override
  Future<ApiResponse> send(ApiRequest r) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final outage = outages.isEmpty ? null : outages.removeAt(0);
    if (outage == 'before') throw const NetworkError();
    log.add('${r.method} ${r.path}');
    ApiResponse a;
    try {
      _decide();
      final b = _route(r);
      a = ApiResponse(b == null ? 204 : 200, b, _id('req'));
    } on ApiError catch (e) {
      a = ApiResponse(e.status, {
        'error': {'code': e.code, 'message': e.code, 'details': e.details},
      }, _id('req'));
    }
    log[log.length - 1] +=
        ' ${a.status}${a.status >= 400 ? ' ${((a.body as Map)['error'] as Map)['code']}' : ''}';
    if (outage == 'after') throw const NetworkError();
    if (outage == 'gateway') return ApiResponse(502, null);
    return a;
  }

  Object? _route(ApiRequest r) {
    final p = r.path.split('/').where((s) => s.isNotEmpty).toList();
    final j = r.json ?? const {}, f = r.fields ?? const {};
    switch ('${r.method} ${r.path}') {
      case 'POST /auth/register':
        final ph = _phone(j['phone']);
        if (_users.containsKey(ph)) _fail(409, 'phone_registered');
        return _sendOtp('register', ph);
      case 'POST /auth/otp/verify':
        return _verifyOtp(_phone(j['phone']), '${j['code']}');
      case 'POST /auth/pin':
        final t = _ticket(
          j['registration_token'],
          'register',
          'invalid_registration_token',
        );
        _checkPin(j['pin'], 'pin');
        if (_users.containsKey(t.phone)) _fail(409, 'phone_registered');
        _tickets.remove(t.id);
        final u = _users[t.phone] = _User(_id('usr'), t.phone, '${j['pin']}');
        return _tokens(u);
      case 'POST /auth/login':
        final u = _users[_phone(j['phone'])];
        if (u == null) _fail(401, 'wrong_credentials');
        _pinOk(u, '${j['pin']}');
        if (u.blocked) _fail(403, 'account_blocked');
        return _tokens(u);
      case 'POST /auth/refresh':
        final t = _refresh.remove(j['refresh_token']);
        if (t == null || t.until.isBefore(now)) _fail(401, 'invalid_token');
        _access.remove(t.pair);
        return _tokens(t.user);
      case 'POST /auth/pin/forgot':
        final ph = _phone(j['phone']);
        if (!_users.containsKey(ph)) _fail(404, 'phone_not_registered');
        final key = '$ph ${isoDay(now)}';
        if ((_forgotCount[key] ?? 0) >= 10)
          _fail(429, 'rate_limited', {'retry_after': 3600});
        final a = _sendOtp('reset', ph);
        _forgotCount[key] = (_forgotCount[key] ?? 0) + 1;
        return a;
      case 'POST /auth/pin/face-challenge':
        final t = _ticket(j['reset_token'], 'reset', 'invalid_reset_token');
        if (!t.face) _fail(409, 'face_not_needed');
        _faceLock(_users[t.phone]!);
        return _challenge('reset ${t.id}');
      case 'POST /auth/pin/face':
        final t = _ticket(f['reset_token'], 'reset', 'invalid_reset_token');
        if (!t.face) _fail(409, 'face_not_needed');
        _face(_users[t.phone]!, 'reset ${t.id}', r);
        t.faceDone = true;
        return null;
      case 'POST /auth/pin/reset':
        final t = _ticket(j['reset_token'], 'reset', 'invalid_reset_token');
        _checkPin(j['pin'], 'pin');
        if (t.face && !t.faceDone) _fail(422, 'face_required');
        final u = _users[t.phone]!;
        if (u.blocked) _fail(403, 'account_blocked');
        _tickets.remove(t.id);
        u
          ..pin = '${j['pin']}'
          ..pinFails = 0
          ..pinLock = null;
        _dropTokens(u);
        return _tokens(u);
    }
    if (r.path == '/v1/face/step') return _step(r);
    if (p.isNotEmpty && p[0] == 'v1') return _kyc(r, p);

    final tk = _access[r.token];
    if (tk == null || !tk.until.isAfter(now)) _fail(401, 'invalid_token');
    final u = tk.user;
    if (u.blocked) _fail(403, 'account_blocked');
    switch ('${r.method} ${r.path}') {
      case 'POST /auth/logout':
        _access.remove(r.token);
        _refresh.removeWhere((_, t) => t.pair == r.token);
        return null;
      case 'POST /auth/logout-all':
        _dropTokens(u);
        return null;
      case 'GET /me':
        final s = _status(u), ok = s == 'approved';
        return {
          'user_id': u.id,
          'phone': u.phone,
          'full_name': ok ? u.card['name'] : null,
          'nrc_no': ok ? u.card['nrc_no'] : null,
          'dob': ok ? '1990-05-03' : null,
          'domicile': ok ? u.card['domicile'] : null,
          'occupation': ok ? u.card['occupation'] : null,
          'kyc': _kycState(u),
          'limits': {
            'can_transfer': ok,
            'daily_limit': ok ? 5000000 : 0,
            'face_required_from': 500000,
          },
        };
      case 'POST /me/pin':
        _checkPin(j['new_pin'], 'new_pin');
        _pinOk(u, '${j['current_pin']}');
        u.pin = '${j['new_pin']}';
        _dropTokens(u, keep: r.token);
        return null;
      case 'POST /me/phone':
        final ph = _phone(j['phone']);
        _pinOk(u, '${j['pin']}');
        if (_users.containsKey(ph)) _fail(409, 'phone_registered');
        u.newPhone = ph;
        return {
          ..._sendOtp('phone ${u.id}', ph),
          'face_required': _status(u) == 'approved',
        };
      case 'POST /me/phone/face-challenge':
        if (_status(u) != 'approved') _fail(409, 'face_not_needed');
        _faceLock(u);
        return _challenge('phone ${u.id}');
      case 'POST /me/phone/verify':
        final ph = _phone(f['phone']);
        final o = _checkOtp('phone ${u.id}', ph, '${f['code']}');
        if (_status(u) == 'approved') {
          if (f['challenge_id'] == null) _fail(422, 'face_required');
          _face(u, 'phone ${u.id}', r); // a failed scan leaves the code usable
        }
        _otps.remove(o.key);
        _users.remove(u.phone);
        u.phone = ph;
        _users[ph] = u;
        return null;
      case 'GET /me/consents/ekyc':
        return _terms(u, r.query?['lang']);
      case 'POST /me/consents':
        if (j['type'] != 'ekyc' || !_termTexts.containsKey(j['lang']))
          _fail(422, 'invalid_request');
        if (j['version'] != termsVersion) _fail(409, 'consent_outdated');
        final at = u.agreed[termsVersion] ??= now;
        return {
          'type': 'ekyc',
          'version': termsVersion,
          'lang': j['lang'],
          'accepted_at': _iso(at),
        };
      case 'POST /me/kyc':
        if (const ['approved', 'needs_review'].contains(_status(u)))
          _fail(409, 'kyc_not_needed');
        if (termsNeeded && u.agreed[termsVersion] == null)
          _fail(409, 'consent_required');
        final s = _Session(
          _id('ses'),
          _id('tok'),
          u,
          now.add(const Duration(minutes: 30)),
        );
        _sessions[s.id] = s;
        u.session = s;
        return {
          'session_id': s.id,
          'session_token': s.token,
          'expires_at': _iso(s.until),
          'ekyc_base_url': null,
        };
      case 'GET /me/kyc':
        return _kycState(u);
      case 'GET /accounts':
        return [
          for (final a in u.accounts)
            {
              'account_id': a.id,
              'account_number': a.number,
              'holder_name': a.holder,
              'currency': 'MMK',
              'balance': a.balance,
            },
        ];
      case 'POST /transfers':
        return _newTransfer(u, j);
      case 'GET /beneficiaries':
        return [for (final b in u.people.reversed) b];
      case 'POST /beneficiaries':
        final a = _bankAccounts['${j['account_number']}'];
        if (a == null) _fail(404, 'recipient_not_found');
        if (a.owner == u) _fail(422, 'same_account');
        final old = u.people
            .where((b) => b['account_number'] == a.number)
            .firstOrNull;
        if (old != null) return old..['nickname'] = j['nickname'];
        final b = <String, dynamic>{
          'beneficiary_id': _id('ben'),
          'account_number': a.number,
          'holder_name': a.holder,
          'nickname': j['nickname'],
          'created_at': _iso(now),
        };
        u.people.add(b);
        return b;
    }
    if (p[0] == 'beneficiaries' && r.method == 'DELETE') {
      final n = u.people.length;
      u.people.removeWhere((b) => b['beneficiary_id'] == p[1]);
      return u.people.length == n ? _fail(404, 'beneficiary_not_found') : null;
    }
    if (p[0] == 'accounts' && p.length == 3)
      return _statement(u, p[1], r.query ?? const {});
    if (p[0] == 'transfers' && p.length >= 2) {
      final t = _transfers[p[1]];
      if (t == null || t.user != u) _fail(404, 'transfer_not_found');
      if (r.method == 'GET') return t.json(now);
      if (p[2] == 'face-challenge') {
        if (!t.face) _fail(409, 'face_not_needed');
        _faceLock(u);
        return _challenge('transfer ${t.id}', payMoves);
      }
      if (p[2] == 'confirm') return _confirm(u, t, r);
    }
    _fail(404, 'not_found');
  }

  // Codes, PINs, tokens ------------------------------------------------------

  String _phone(Object? raw) =>
      normalizePhone('${raw ?? ''}') ?? _fail(422, 'invalid_phone');

  void _checkPin(Object? pin, String field) {
    if (!RegExp(r'^\d{6}$').hasMatch('$pin'))
      _fail(422, 'invalid_request', {
        'fields': [
          {'field': field, 'problem': 'pattern'},
        ],
      });
  }

  void _pinOk(_User u, String pin) {
    final lock = u.pinLock;
    if (lock != null && lock.isAfter(now))
      _fail(423, 'pin_locked', {'retry_after': lock.difference(now).inSeconds});
    if (u.pin == pin) {
      u.pinFails = 0;
      return;
    }
    if (++u.pinFails >= 5) {
      u
        ..pinFails = 0
        ..pinLock = now.add(const Duration(minutes: 15));
      _fail(423, 'pin_locked', {'retry_after': 900});
    }
    _fail(401, 'wrong_credentials', {'attempts_left': 5 - u.pinFails});
  }

  Json _tokens(_User u) {
    final a = _id('at'), f = _id('rt');
    _access[a] = _Token(u, now.add(const Duration(minutes: 15)), a);
    _refresh[f] = _Token(u, now.add(const Duration(days: 30)), a);
    return {
      'access_token': a,
      'refresh_token': f,
      'token_type': 'bearer',
      'expires_in': 900,
    };
  }

  void _dropTokens(_User u, {String? keep}) {
    _access.removeWhere((k, t) => t.user == u && k != keep);
    _refresh.removeWhere((_, t) => t.user == u && t.pair != keep);
  }

  Json _sendOtp(String use, String phone) {
    final key = '$use $phone', old = _otps[key];
    if (old != null && now.difference(old.at).inSeconds < 60) {
      _fail(429, 'otp_too_soon', {
        'retry_after': 60 - now.difference(old.at).inSeconds,
      });
    }
    _otps[key] = _Otp(key, now);
    return {
      'phone': phone,
      'expires_in': 300,
      'resend_after': 60,
      'demo_otp': '123456',
    };
  }

  _Otp _checkOtp(String use, String phone, String code) {
    final o = _otps['$use $phone'];
    if (o == null || o.fails >= 5 || now.difference(o.at).inSeconds >= 300)
      _fail(410, 'otp_expired');
    if (code != '123456') {
      o.fails++;
      if (o.fails >= 5) _fail(410, 'otp_expired');
      _fail(401, 'otp_wrong', {'attempts_left': 5 - o.fails});
    }
    return o;
  }

  Json _verifyOtp(String phone, String code) {
    final reset = _otps['reset $phone'], reg = _otps['register $phone'];
    final use = reset != null && (reg == null || reset.at.isAfter(reg.at))
        ? 'reset'
        : 'register';
    _otps.remove(_checkOtp(use, phone, code).key);
    final face = use == 'reset' && _status(_users[phone]!) == 'approved';
    final t = _Ticket(
      _id('tkt'),
      use,
      phone,
      now.add(const Duration(minutes: 10)),
      face,
    );
    _tickets[t.id] = t;
    return {
      'registration_token': use == 'register' ? t.id : null,
      'reset_token': use == 'reset' ? t.id : null,
      'face_required': face,
      'expires_in': 600,
    };
  }

  _Ticket _ticket(Object? id, String use, String code) {
    final t = _tickets[id];
    if (t == null || t.use != use || !t.until.isAfter(now)) _fail(401, code);
    return t;
  }

  // Face scans ---------------------------------------------------------------

  Json _challenge(String use, [List<String>? moves]) {
    _challenges.removeWhere((_, c) => c.use == use);
    final acts =
        moves ?? (['turn_right', 'turn_left', 'move_closer']..shuffle(_rnd));
    final c = _Challenge(
      _id('chl'),
      use,
      now.add(const Duration(minutes: 2)),
      acts.length + 1,
    );
    _challenges[c.id] = c;
    return {
      'challenge_id': c.id,
      'actions': acts,
      'frames_required': c.frames,
      'expires_at': _iso(c.until),
    };
  }

  /// `POST /v1/face/step`: only a guide. It needs no token, costs no try and keeps the challenge.
  Json _step(ApiRequest r) {
    final c = _challenges[r.fields?['challenge_id']];
    if (c == null || !c.until.isAfter(now)) _fail(409, 'challenge_invalid');
    c.calls.removeWhere((t) => now.difference(t).inSeconds >= 60);
    if (c.calls.length >= 200)
      _fail(429, 'rate_limited', {
        'retry_after': 60 - now.difference(c.calls.first).inSeconds,
      });
    c.calls.add(now);
    final n = int.tryParse('${r.fields?['step']}');
    if (n == null || n < 0 || n >= c.frames || n > c.passed)
      _fail(422, 'bad_step');
    final f = (r.files ?? const []).where((f) => f.field == 'frame').toList();
    if (f.length != 1 || f.first.bytes.isEmpty) _fail(422, 'invalid_image');
    if (stepErrors.isNotEmpty) {
      final e = stepErrors.removeAt(0);
      if (e == 'bad_step') c.passed = 0;
      _fail(
        switch (e) {
          'rate_limited' => 429,
          'engine_unavailable' => 503,
          'challenge_invalid' => 409,
          _ => 422,
        },
        e,
        e == 'rate_limited' ? {'retry_after': 1} : const {},
      );
    }
    if (n < c.passed) {
      if (stepOnce) _fail(422, 'bad_step');
      if (stepSlips.isEmpty) return {'done': true, 'hint': null};
      return {'done': false, 'hint': stepSlips.removeAt(0)};
    }
    if (stepHints.isNotEmpty)
      return {'done': false, 'hint': stepHints.removeAt(0)};
    if (++c.asked < stepAsks) return {'done': false, 'hint': 'not_yet'};
    c
      ..passed = n + 1
      ..asked = 0;
    return {'done': true, 'hint': null};
  }

  _Challenge _take(String use, Object? id) {
    final c = _challenges[id];
    if (c == null || c.use != use || !c.until.isAfter(now))
      _fail(409, 'challenge_invalid');
    return c;
  }

  void _faceLock(_User u) {
    final l = u.faceLock;
    if (l != null && l.isAfter(now))
      _fail(429, 'face_locked', {'retry_after': l.difference(now).inSeconds});
  }

  void _face(_User u, String use, ApiRequest r) {
    _faceLock(u);
    final c = _take(use, r.fields?['challenge_id']);
    if ((r.files ?? const []).where((f) => f.field == 'frames').length !=
        c.frames)
      _fail(422, 'bad_frame_count');
    _challenges.remove(c.id);
    final bad = faceProblems.isEmpty ? 'ok' : faceProblems.removeAt(0);
    if (bad == 'ok') {
      u.faceFails = 0;
      return;
    }
    if (bad == 'not_verified' && ++u.faceFails >= 3) {
      u
        ..faceFails = 0
        ..faceLock = now.add(const Duration(minutes: 15));
      _fail(429, 'face_locked', {'retry_after': 900});
    }
    _fail(403, 'face_not_verified', {
      'problem': bad,
      'attempts_left': 3 - u.faceFails,
    });
  }

  // eKYC ---------------------------------------------------------------------

  /// Sample texts. The real ones are written by the bank and come from its server.
  static const _termTexts = {
    'en': (
      'Consent to check who you are',
      'To open your account, the bank must check who you are. If you agree, the bank will:\n'
          '- keep the photos of both sides of your NRC card\n'
          '- keep the photos of your face from the scan\n'
          '- compare your face with the photo on the card\n'
          '- compare your face with other customers, to stop fraud\n'
          '\n'
          'This is a sample text for the demo.',
    ),
    'my': (
      'သင့်ကို စစ်ဆေးရန် သဘောတူညီချက်',
      'အကောင့်ဖွင့်ရန် ဘဏ်သည် သင်မည်သူဖြစ်ကြောင်း စစ်ဆေးရပါမည်။ သင်သဘောတူပါက ဘဏ်သည်\n'
          '- မှတ်ပုံတင်ကတ် နှစ်ဖက် ဓာတ်ပုံကို သိမ်းဆည်းပါမည်\n'
          '- စစ်ဆေးစဉ် ရိုက်ထားသော မျက်နှာဓာတ်ပုံကို သိမ်းဆည်းပါမည်\n'
          '- သင့်မျက်နှာကို ကတ်ပေါ်ရှိ ဓာတ်ပုံနှင့် နှိုင်းယှဉ်ပါမည်\n'
          '- လိမ်လည်မှု ကာကွယ်ရန် သင့်မျက်နှာကို အခြားဖောက်သည်များနှင့် နှိုင်းယှဉ်ပါမည်\n'
          '\n'
          'ဤစာသည် နမူနာသာ ဖြစ်ပါသည်။',
    ),
    'vi': (
      'Đồng ý xác minh danh tính',
      'Để mở tài khoản, ngân hàng cần xác minh bạn là ai.',
    ),
  };

  Json _terms(_User u, String? lang) {
    final l = _termTexts.containsKey(lang) ? lang! : 'my', t = _termTexts[l]!;
    final at = u.agreed[termsVersion];
    return {
      'type': 'ekyc',
      'version': termsVersion,
      'lang': l,
      'title': t.$1,
      'text': t.$2,
      'required': termsNeeded,
      'accepted_at': at == null ? null : _iso(at),
    };
  }

  String _status(_User u) {
    final s = u.session;
    if (s == null) return 'none';
    if (s.status == 'in_progress' && !s.until.isAfter(now)) return 'expired';
    return s.status;
  }

  Json _kycState(_User u) => {
    'status': _status(u),
    'session_id': u.session?.id,
    'reasons': u.session?.reasons ?? const <String>[],
  };

  static const _front = {
    'nrc_no': '၁၂/ကမရ(နိုင်)၁၂၃၄၅၆',
    'issue_date': '၁၂-၀၃-၂၀၁၅',
    'name': 'မောင်မောင်',
    'father_name': 'ဦးကျော်',
    'dob': '၀၃-၀၅-၁၉၉၀',
    'ethnicity_religion': 'ဗမာ၊ ဗုဒ္ဓ',
    'height': '၅ ပေ ၇ လက်မ',
    'blood_type': 'O',
    'birthmark': 'ညာလက်တွင် မှဲ့',
  };
  static const _back = {
    'sr_no': 'AB ၀၁၂၃၄၅',
    'occupation': 'ကျောင်းသား',
    'domicile': 'မန္တလေးမြို့',
  };

  Object? _kyc(ApiRequest r, List<String> p) {
    final s = _sessions[p.length > 2 ? p[2] : ''];
    if (s == null) _fail(404, 'session_not_found');
    if (r.token != s.token) _fail(401, 'invalid_session_token');
    s.calls.removeWhere((t) => now.difference(t).inSeconds >= 60);
    if (s.calls.length >= 30)
      _fail(429, 'rate_limited', {
        'retry_after': 60 - now.difference(s.calls.first).inSeconds,
      });
    s.calls.add(now);
    final what = p.skip(3).join('/');
    final open = s.status == 'in_progress';
    if (what == 'submit' && !open)
      return _session(s); // asking again gives the same answer
    if (!s.until.isAfter(now)) _fail(410, 'session_expired');
    if (r.method == 'GET') return _session(s);
    if (!open) _fail(409, 'session_closed');
    switch (what) {
      case 'documents':
        final side = r.fields?['side'];
        final bad = docProblems.isEmpty ? 'ok' : docProblems.removeAt(0);
        if (bad != 'ok')
          return {
            'side': side,
            'accepted': false,
            'problem': bad,
            'fields': <String, dynamic>{},
          };
        final read = {
          for (final e in (side == 'front' ? _front : _back).entries)
            e.key: <String, dynamic>{
              'value': e.value,
              'ocr_value': e.value,
              'normalized': e.value,
              'confidence': e.key == 'father_name' ? 0.61 : 0.99,
              'needs_review': e.key == 'father_name',
              'edited': false,
            },
        };
        s.fields.addAll(read);
        if (side == 'front') {
          s
            ..front = true
            ..face = false;
        } else {
          s.back = true;
        }
        return {
          'side': side,
          'accepted': true,
          'problem': null,
          'fields': read,
        };
      case 'fields':
        for (final e in (r.json!['fields'] as Map).entries) {
          if (!_front.containsKey(e.key) && !_back.containsKey(e.key))
            _fail(422, 'unknown_field');
          final f = s.fields['${e.key}'];
          if (f == null) _fail(409, 'document_missing');
          f
            ..['value'] = e.value
            ..['edited'] = true
            ..['needs_review'] = false;
        }
        return _session(s);
      case 'face/challenge':
        if (!s.front) _fail(409, 'document_missing');
        return _challenge('kyc ${s.id}');
      case 'face':
        if (!s.front) _fail(409, 'document_missing');
        final c = _take('kyc ${s.id}', r.fields?['challenge_id']);
        if (r.files?.length != c.frames) _fail(422, 'bad_frame_count');
        _challenges.remove(c.id);
        final bad = faceProblems.isEmpty ? 'ok' : faceProblems.removeAt(0);
        if (bad == 'not_verified') s.left--;
        s.matched = bad == 'ok';
        if (bad == 'ok' || s.left <= 0)
          s.face = true; // out of tries: a person will look at it
        return {
          'passed': bad == 'ok',
          'problem': bad == 'ok' ? null : bad,
          'attempts_left': max(0, s.left),
        };
      case 'submit':
        if (s.missing.isNotEmpty)
          _fail(409, 'steps_missing', {'missing_steps': s.missing});
        s
          ..status = 'needs_review'
          ..decideAt = autoApprove == null || !s.clean
              ? null
              : now.add(autoApprove!)
          ..reasons = const ['verification'];
        return _session(s);
    }
    _fail(404, 'not_found');
  }

  Json _session(_Session s) => {
    'session_id': s.id,
    'external_user_id': s.user.id,
    'status': s.status,
    'missing_steps': s.missing,
    'fields': s.fields,
    'face': null,
    'recapture': null,
    'reasons': const <String>[],
    'expires_at': _iso(s.until),
    'decided_at': null,
  };

  void _decide() {
    for (final u in _users.values) {
      final at = u.session?.decideAt;
      if (at != null && !now.isBefore(at)) review(u.phone, approve: true);
    }
  }

  /// What a bank clerk does in the CMS.
  void review(
    String phone, {
    required bool approve,
    List<String> reasons = const ['low_confidence:nrc_no', 'verification'],
  }) {
    final u = _users[normalizePhone(phone)]!, s = u.session!;
    if (s.status != 'needs_review') return;
    s
      ..status = approve ? 'approved' : 'rejected'
      ..reasons = approve ? const [] : reasons;
    if (!approve) return;
    u.card = {
      for (final e in s.fields.entries) e.key: '${(e.value as Map)['value']}',
    };
    final a = _Acc(
      _id('acc'),
      '${2350000000 + _rnd.nextInt(9999999)}',
      u.card['name']!,
      0,
      u,
    );
    u.accounts.add(a);
    _bankAccounts[a.number] = a;
    _post(a, 'in', 3000000, 'Account opening', '');
  }

  /// Money that arrives from someone else.
  void deposit(String phone, int amount, String who, String note) => _post(
    _users[normalizePhone(phone)]!.accounts.first,
    'in',
    amount,
    who,
    note,
  );

  void block(String phone) => _users[normalizePhone(phone)]!.blocked = true;
  String? waitingPhone() => _users.values
      .where((u) => _status(u) == 'needs_review')
      .firstOrNull
      ?.phone;

  // Money --------------------------------------------------------------------

  void _post(_Acc a, String dir, int amount, String who, String note) {
    a.balance += dir == 'in' ? amount : -amount;
    a.log.insert(0, {
      'transaction_id': _id('txn'),
      'direction': dir,
      'amount': amount,
      'balance_after': a.balance,
      'counterparty': who,
      'note': note,
      'created_at': _iso(now),
      '_at': now,
    });
  }

  List<Json> _statement(_User u, String id, Map<String, String> q) {
    final a =
        u.accounts.where((a) => a.id == id).firstOrNull ??
        _fail(404, 'account_not_found');
    for (final k in ['from', 'to']) {
      if (q[k] != null && !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(q[k]!))
        _fail(422, 'bad_date');
    }
    final rows = a.log.where((t) {
      final day = isoDay(t['_at'] as DateTime);
      return (q['from'] == null || day.compareTo(q['from']!) >= 0) &&
          (q['to'] == null || day.compareTo(q['to']!) <= 0) &&
          (q['direction'] == null || q['direction'] == t['direction']);
    });
    return [
      for (final t
          in rows
              .skip(int.parse(q['offset'] ?? '0'))
              .take(int.parse(q['limit'] ?? '20')))
        {
          for (final e in t.entries)
            if (e.key != '_at') e.key: e.value,
        },
    ];
  }

  /// The guide counts the day in UTC, so it turns over at 6:30 in Myanmar.
  int _sentToday(_User u) => _transfers.values
      .where(
        (t) =>
            t.user == u &&
            t.done != null &&
            _iso(t.done!).substring(0, 10) == _iso(now).substring(0, 10),
      )
      .fold(0, (n, t) => n + t.amount);

  void _affordable(_User u, _Acc from, int amount) {
    if (amount > from.balance)
      _fail(409, 'insufficient_funds', {'balance': from.balance});
    final left = 5000000 - _sentToday(u);
    if (amount > left) _fail(409, 'daily_limit', {'remaining': left});
  }

  Json _newTransfer(_User u, Json j) {
    final from =
        u.accounts.where((a) => a.id == j['from_account_id']).firstOrNull ??
        _fail(404, 'account_not_found');
    final to =
        _bankAccounts['${j['to_account_number']}'] ??
        _fail(404, 'recipient_not_found');
    if (to == from) _fail(422, 'same_account');
    final amount = (j['amount'] as num).toInt();
    if (amount <= 0 || '${j['note'] ?? ''}'.length > 140)
      _fail(422, 'invalid_request', {
        'fields': [
          {'field': amount <= 0 ? 'amount' : 'note', 'problem': 'range'},
        ],
      });
    _affordable(u, from, amount);
    final t = _Transfer(
      _id('trf'),
      u,
      from,
      to,
      amount,
      '${j['note'] ?? ''}',
      now,
      amount >= 500000,
    );
    _transfers[t.id] = t;
    return t.json(now);
  }

  Json _confirm(_User u, _Transfer t, ApiRequest r) {
    if (t.done != null) return t.json(now); // never charged twice
    if (t.expired(now)) _fail(410, 'transfer_expired');
    _pinOk(u, '${r.fields?['pin']}');
    if (t.face) {
      if (r.fields?['challenge_id'] == null) _fail(422, 'face_required');
      _face(u, 'transfer ${t.id}', r);
    }
    _affordable(u, t.from, t.amount);
    t.done = now;
    _post(t.from, 'out', t.amount, t.to.holder, t.note);
    _post(t.to, 'in', t.amount, t.from.holder, t.note);
    return t.json(now);
  }
}

class _User {
  _User(this.id, this.phone, this.pin);
  final String id;
  String phone, pin;
  String? newPhone;
  bool blocked = false;
  int pinFails = 0, faceFails = 0;
  DateTime? pinLock, faceLock;
  _Session? session;
  Map<String, String> card = {};

  /// When each version of the text was agreed to.
  final agreed = <String, DateTime>{};
  final accounts = <_Acc>[];
  final people = <Json>[];
}

class _Token {
  _Token(this.user, this.until, this.pair);
  final _User user;
  final DateTime until;
  final String pair;
}

class _Otp {
  _Otp(this.key, this.at);
  final String key;
  final DateTime at;
  int fails = 0;
}

class _Ticket {
  _Ticket(this.id, this.use, this.phone, this.until, this.face);
  final String id, use, phone;
  final DateTime until;
  final bool face;
  bool faceDone = false;
}

class _Challenge {
  _Challenge(this.id, this.use, this.until, this.frames);
  final String id, use;
  final DateTime until;
  final int frames;

  /// How many steps are done, and how often the next one was asked about.
  int passed = 0, asked = 0;
  final calls = <DateTime>[];
}

class _Session {
  _Session(this.id, this.token, this.user, this.until);
  final String id, token;
  final _User user;
  final DateTime until;
  String status = 'in_progress';
  List<String> reasons = const [];
  bool front = false, back = false, face = false;
  int left = 3;
  final fields = <String, dynamic>{};
  final calls = <DateTime>[];

  /// When this request is approved by itself, or null for a person.
  DateTime? decideAt;
  bool matched = false;

  /// Nothing for a person to look at: the face matched, and the number, name and birthday are as read.
  bool get clean =>
      matched &&
      ![
        'nrc_no',
        'name',
        'dob',
      ].any((k) => (fields[k] as Map?)?['edited'] == true);
  List<String> get missing => [
    if (!front) 'document_front',
    if (!back) 'document_back',
    if (!face) 'face',
  ];
}

class _Acc {
  _Acc(this.id, this.number, this.holder, this.balance, this.owner);
  final String id, number, holder;
  int balance;
  final _User? owner;
  final log = <Json>[];
}

class _Transfer {
  _Transfer(
    this.id,
    this.user,
    this.from,
    this.to,
    this.amount,
    this.note,
    this.at,
    this.face,
  );
  final String id, note;
  final _User user;
  final _Acc from, to;
  final int amount;
  final DateTime at;
  final bool face;
  DateTime? done;
  bool expired(DateTime now) =>
      done == null && now.difference(at).inMinutes >= 10;
  Json json(DateTime now) => {
    'transfer_id': id,
    'status': done != null
        ? 'completed'
        : expired(now)
        ? 'expired'
        : 'pending',
    'requires': ['pin', if (face) 'face'],
    'from_account_id': from.id,
    'to_account_number': to.number,
    'to_name': to.holder,
    'amount': amount,
    'note': note,
    'created_at': MockServer._iso(at),
    'completed_at': done == null ? null : MockServer._iso(done!),
  };
}

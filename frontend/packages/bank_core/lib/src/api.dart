import 'dart:typed_data';

import 'models.dart';
import 'net.dart';

/// The endpoints that the app uses, with token handling.
class BankApi {
  BankApi(this._net, this._store, {DateTime Function()? now})
    : now = now ?? DateTime.now;

  final Transport _net;
  final SecureStore _store;
  final DateTime Function() now;

  /// Called once when the tokens can no longer be renewed.
  void Function()? onSignedOut;

  String? _access, _refresh;
  Future<void>? _refreshing;

  bool get hasTokens => _refresh != null;

  Future<void> loadTokens() async {
    _access = await _store.read('access');
    _refresh = await _store.read('refresh');
  }

  Future<void> clearTokens() async {
    _access = _refresh = null;
    await _store.delete('access');
    await _store.delete('refresh');
  }

  Future<void> _saveTokens(Object? body) async {
    final j = asJson(body);
    _access = '${j['access_token']}';
    _refresh = '${j['refresh_token']}';
    // The old pair is dead already, so both are written before anything else runs.
    await _store.write('access', _access!);
    await _store.write('refresh', _refresh!);
  }

  Future<Object?> _send(ApiRequest r) async {
    final a = await _net.send(r);
    if (a.status >= 200 && a.status < 300) return a.body;
    throw ApiError.from(a);
  }

  /// Sends with the access token. Renews it once on `invalid_token`, and only then:
  /// `wrong_credentials` is a 401 as well, but it means a wrong PIN.
  Future<Object?> _bank(ApiRequest Function(String token) build) async {
    final used = _access;
    if (used == null) throw ApiError(401, 'invalid_token', const {});
    try {
      return await _send(build(used));
    } on ApiError catch (e) {
      if (e.code != 'invalid_token') rethrow;
    }
    // Another request may have renewed the pair while this one was on its way.
    if (_access == used)
      await (_refreshing ??= _renew().whenComplete(() => _refreshing = null));
    final fresh = _access;
    if (fresh == null) throw ApiError(401, 'invalid_token', const {});
    return _send(build(fresh));
  }

  Future<void> _renew() async {
    try {
      await _saveTokens(
        await _send(
          ApiRequest(
            'POST',
            '/auth/refresh',
            json: {'refresh_token': _refresh},
          ),
        ),
      );
    } on ApiError catch (e) {
      if (e.code == 'invalid_token') {
        await clearTokens();
        onSignedOut?.call();
      }
      rethrow;
    }
  }

  static List<FilePart> _frames(List<Uint8List> f) => [
    for (var i = 0; i < f.length; i++)
      FilePart('frames', '$i.jpg', 'image/jpeg', f[i]),
  ];

  // Sign up, sign in -------------------------------------------------------

  Future<OtpTicket> register(String phone) async => OtpTicket.from(
    asJson(
      await _send(ApiRequest('POST', '/auth/register', json: {'phone': phone})),
    ),
    now(),
  );

  Future<Json> verifyOtp(String phone, String code) async => asJson(
    await _send(
      ApiRequest(
        'POST',
        '/auth/otp/verify',
        json: {'phone': phone, 'code': code},
      ),
    ),
  );

  Future<void> createPin(String token, String pin) async => _saveTokens(
    await _send(
      ApiRequest(
        'POST',
        '/auth/pin',
        json: {'registration_token': token, 'pin': pin},
      ),
    ),
  );

  Future<void> login(String phone, String pin) async => _saveTokens(
    await _send(
      ApiRequest('POST', '/auth/login', json: {'phone': phone, 'pin': pin}),
    ),
  );

  Future<void> logout({bool everywhere = false}) => _bank(
    (t) => ApiRequest(
      'POST',
      everywhere ? '/auth/logout-all' : '/auth/logout',
      token: t,
    ),
  );

  // Forgotten PIN ----------------------------------------------------------

  Future<OtpTicket> forgotPin(String phone) async => OtpTicket.from(
    asJson(
      await _send(
        ApiRequest('POST', '/auth/pin/forgot', json: {'phone': phone}),
      ),
    ),
    now(),
  );

  Future<Challenge> resetChallenge(String token) async => Challenge.from(
    asJson(
      await _send(
        ApiRequest(
          'POST',
          '/auth/pin/face-challenge',
          json: {'reset_token': token},
        ),
      ),
    ),
  );

  Future<void> resetFace(
    String token,
    String challenge,
    List<Uint8List> frames,
  ) => _send(
    ApiRequest(
      'POST',
      '/auth/pin/face',
      fields: {'reset_token': token, 'challenge_id': challenge},
      files: _frames(frames),
    ),
  );

  Future<void> resetPin(String token, String pin) async => _saveTokens(
    await _send(
      ApiRequest(
        'POST',
        '/auth/pin/reset',
        json: {'reset_token': token, 'pin': pin},
      ),
    ),
  );

  // Me ---------------------------------------------------------------------

  Future<Me> me() async =>
      Me.from(asJson(await _bank((t) => ApiRequest('GET', '/me', token: t))));

  Future<void> changePin(String current, String next) => _bank(
    (t) => ApiRequest(
      'POST',
      '/me/pin',
      token: t,
      json: {'current_pin': current, 'new_pin': next},
    ),
  );

  Future<OtpTicket> changePhone(String phone, String pin) async =>
      OtpTicket.from(
        asJson(
          await _bank(
            (t) => ApiRequest(
              'POST',
              '/me/phone',
              token: t,
              json: {'phone': phone, 'pin': pin},
            ),
          ),
        ),
        now(),
      );

  Future<Challenge> phoneChallenge() async => Challenge.from(
    asJson(
      await _bank(
        (t) => ApiRequest('POST', '/me/phone/face-challenge', token: t),
      ),
    ),
  );

  Future<void> verifyPhone(
    String phone,
    String code, {
    String? challenge,
    List<Uint8List>? frames,
  }) => _bank(
    (t) => ApiRequest(
      'POST',
      '/me/phone/verify',
      token: t,
      fields: {'phone': phone, 'code': code, 'challenge_id': ?challenge},
      files: frames == null ? null : _frames(frames),
    ),
  );

  // Face scans -------------------------------------------------------------

  /// Asks whether the person is doing step [step] of the scan: 0 is looking straight, then each action in turn.
  /// It only guides them. It costs no try, and the scan itself is judged again at the end.
  Future<StepAnswer> faceStep(
    String challenge,
    int step,
    Uint8List frame,
  ) async => StepAnswer.from(
    asJson(
      await _send(
        ApiRequest(
          'POST',
          '/v1/face/step',
          fields: {'challenge_id': challenge, 'step': '$step'},
          files: [FilePart('frame', '$step.jpg', 'image/jpeg', frame)],
        ),
      ),
    ),
  );

  // eKYC -------------------------------------------------------------------

  /// What the person agrees to before the check, in the words of the bank.
  Future<Terms> terms(String lang) async => Terms.from(
    asJson(
      await _bank(
        (t) => ApiRequest(
          'GET',
          '/me/consents/ekyc',
          token: t,
          query: {'lang': lang},
        ),
      ),
    ),
  );

  Future<void> agree(Terms t) => _bank(
    (k) => ApiRequest(
      'POST',
      '/me/consents',
      token: k,
      json: {'type': 'ekyc', 'version': t.version, 'lang': t.lang},
    ),
  );

  Future<Json> openKyc() async =>
      asJson(await _bank((t) => ApiRequest('POST', '/me/kyc', token: t)));
  Future<Json> kyc() async =>
      asJson(await _bank((t) => ApiRequest('GET', '/me/kyc', token: t)));

  Future<Json> session(String id, String token) async =>
      asJson(await _send(ApiRequest('GET', '/v1/sessions/$id', token: token)));

  Future<Json> document(
    String id,
    String token,
    String side,
    Uint8List image,
  ) async => asJson(
    await _send(
      ApiRequest(
        'POST',
        '/v1/sessions/$id/documents',
        token: token,
        fields: {'side': side},
        files: [FilePart('image', '$side.jpg', 'image/jpeg', image)],
      ),
    ),
  );

  Future<Json> editFields(
    String id,
    String token,
    Map<String, String> changed,
  ) async => asJson(
    await _send(
      ApiRequest(
        'PATCH',
        '/v1/sessions/$id/fields',
        token: token,
        json: {'fields': changed},
      ),
    ),
  );

  Future<Challenge> kycChallenge(String id, String token) async =>
      Challenge.from(
        asJson(
          await _send(
            ApiRequest('POST', '/v1/sessions/$id/face/challenge', token: token),
          ),
        ),
      );

  Future<FaceResult> kycFace(
    String id,
    String token,
    String challenge,
    List<Uint8List> frames,
  ) async => FaceResult.from(
    asJson(
      await _send(
        ApiRequest(
          'POST',
          '/v1/sessions/$id/face',
          token: token,
          fields: {'challenge_id': challenge},
          files: _frames(frames),
        ),
      ),
    ),
  );

  Future<Json> submitKyc(String id, String token) async => asJson(
    await _send(ApiRequest('POST', '/v1/sessions/$id/submit', token: token)),
  );

  // Money ------------------------------------------------------------------

  Future<List<Account>> accounts() async => [
    for (final j in asList(
      await _bank((t) => ApiRequest('GET', '/accounts', token: t)),
    ))
      Account.from(j),
  ];

  Future<List<Txn>> transactions(
    String account, {
    int limit = 20,
    int offset = 0,
    String? from,
    String? to,
    String? direction,
  }) async => [
    for (final j in asList(
      await _bank(
        (t) => ApiRequest(
          'GET',
          '/accounts/$account/transactions',
          token: t,
          query: {
            'limit': '$limit',
            'offset': '$offset',
            'from': ?from,
            'to': ?to,
            'direction': ?direction,
          },
        ),
      ),
    ))
      Txn.from(j),
  ];

  Transfer _transfer(Object? body, {bool fresh = false}) {
    final j = asJson(body);
    // A new order counts from this phone's own clock, which may differ from the server's.
    final start = fresh ? now() : DateTime.parse('${j['created_at']}');
    return Transfer.from(j, start.add(const Duration(minutes: 10)));
  }

  Future<Transfer> createTransfer(
    String from,
    String to,
    int amount,
    String note,
  ) async => _transfer(
    await _bank(
      (t) => ApiRequest(
        'POST',
        '/transfers',
        token: t,
        json: {
          'from_account_id': from,
          'to_account_number': to,
          'amount': amount,
          'note': note,
        },
      ),
    ),
    fresh: true,
  );

  Future<Transfer> transfer(String id) async => _transfer(
    await _bank((t) => ApiRequest('GET', '/transfers/$id', token: t)),
  );

  Future<Challenge> transferChallenge(String id) async => Challenge.from(
    asJson(
      await _bank(
        (t) => ApiRequest('POST', '/transfers/$id/face-challenge', token: t),
      ),
    ),
  );

  /// Multipart even when only the PIN is sent.
  Future<Transfer> confirmTransfer(
    String id,
    String pin, {
    String? challenge,
    List<Uint8List>? frames,
  }) async => _transfer(
    await _bank(
      (t) => ApiRequest(
        'POST',
        '/transfers/$id/confirm',
        token: t,
        fields: {'pin': pin, 'challenge_id': ?challenge},
        files: frames == null ? null : _frames(frames),
      ),
    ),
  );

  Future<List<Person>> people() async => [
    for (final j in asList(
      await _bank((t) => ApiRequest('GET', '/beneficiaries', token: t)),
    ))
      Person.from(j),
  ];

  Future<Person> savePerson(String number, String nickname) async =>
      Person.from(
        asJson(
          await _bank(
            (t) => ApiRequest(
              'POST',
              '/beneficiaries',
              token: t,
              json: {'account_number': number, 'nickname': nickname},
            ),
          ),
        ),
      );

  Future<void> deletePerson(String id) =>
      _bank((t) => ApiRequest('DELETE', '/beneficiaries/$id', token: t));
}

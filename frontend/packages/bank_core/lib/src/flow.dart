import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'api.dart';
import 'format.dart';
import 'models.dart';
import 'net.dart';
import 'qr.dart';
import 'scan.dart';

enum Screen {
  splash,
  welcome,
  phone,
  otp,
  newPin,
  login,
  offerBio,
  home,
  consent,
  cardFront,
  cardBack,
  review,
  face,
  ready, //
  waiting,
  statement,
  send,
  transfer,
  chat,
  templates,
  confirm,
  pin,
  facePhoto,
  done,
  people,
  profile,
  details,
  notices,
  qr,
  qrMine,
  qrPhoto,
  changePin,
  changePhone,
  blocked,
}

/// Why a code was sent, or why the face is scanned outside the eKYC.
enum Purpose { register, reset, changePhone, transfer }

/// What is known about the number on the form. [later]: nobody can be asked yet, so the name shows before the PIN.
/// [failed]: the question got no answer.
enum Look { idle, busy, found, missing, own, later, failed }

enum Period { thisMonth, lastMonth, all }

/// A text key with its values, shown in the chosen language.
class Msg {
  const Msg(this.key, {this.args = const {}, this.good = false});
  final String key;
  final Map<String, Object> args;
  final bool good;
}

/// Every rule about which screen follows which. The Flutter app and the browser demo only draw this.
class AppFlow {
  AppFlow({
    required Transport net,
    required this.store,
    required this.bio,
    this.finder,
    this.banks = const ['Demo Bank'],
    this.lookPause = Duration.zero,
    this.pace = ScanPace.none,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now {
    api = BankApi(net, store, now: this.now)..onSignedOut = _signedOut;
  }

  /// Leave the app for longer than this and it locks.
  static const lockAfter = Duration(minutes: 5);

  late final BankApi api;
  final SecureStore store;
  final Biometrics bio;

  /// Without it the form takes account numbers only, and a new name shows on the sheet before the PIN.
  /// When the backend can tell a name by its number, passing that call here is all it takes.
  final NameFinder? finder;

  /// More than one only once the backend can send to other banks.
  final List<String> banks;

  /// How long the typing must rest before [finder] is asked.
  final Duration lookPause;
  final DateTime Function() now;

  /// For the crash reporter.
  void Function(Object, StackTrace)? onBug;

  final _listeners = <void Function()>[];
  void addListener(void Function() f) => _listeners.add(f);
  void removeListener(void Function() f) => _listeners.remove(f);
  void _tell() {
    for (final f in [..._listeners]) {
      f();
    }
  }

  // State ------------------------------------------------------------------

  String lang = 'en';
  List<Screen> stack = [Screen.splash];
  Screen get screen => stack.last;
  bool busy = false, locked = false;
  Msg? msg;

  String? phone;
  bool bioOn = false, bioReady = false;

  /// This phone has Face ID or a fingerprint set up.
  bool bioHere = false;

  /// Who used this phone last, for the sign-in screen and for "My QR" before signing in.
  String? lastName, lastAccount;

  /// Chosen on the sign-in screen: a transfer right after it, to this number. Empty for no number yet.
  String? _next;

  /// A photo from the gallery: where it is, the account number in its code, and the name if it is known.
  String? photoPath, photoTo, photoName;

  /// Why the photo is of no use.
  String photoBad = 'photo_none';
  Purpose purpose = Purpose.register;
  OtpTicket? otp;
  String? _regToken, _resetToken, _pin, _code;
  DateTime? pinLock, faceLock;

  Me? me;
  List<Account> accounts = [];
  List<Txn> recent = [], week = [];
  List<Person> people = [];

  String? _sid, _stoken;
  DateTime? kycUntil;
  Map<String, KycField> fields = {};
  Set<String> missing = {};
  bool reviewed = false;
  int faceLeft = 3;

  /// Just sent: for a moment the bank may still decide by itself, so nobody is told to come back later yet.
  static const checkFor = Duration(seconds: 15);
  DateTime? _checkUntil;
  bool get checking => _checkUntil != null && shouldPoll;

  Challenge? challenge;

  Transfer? transfer;
  String? fromId;
  String toNumber = '', note = '', nickname = '';
  int amount = 0;
  bool save = false, asTemplate = false;

  /// The form: how the person is named, the digits typed so far, and what they lead to.
  SendBy by = SendBy.account;
  String typed = '', bank = '';
  Look look = Look.idle;
  Found? _found;

  /// Goes up with each new form, so that no old text stays in its boxes.
  int formNo = 0;
  String get foundName => _found?.name ?? '';
  bool get toReady => look == Look.found || look == Look.later;
  bool get canSave =>
      toReady && !people.any((p) => p.number == (_found?.number ?? typed));

  /// Transfers to do again. They are kept on this phone only.
  List<Template> templates = [];

  Person? chatWith;
  List<Txn> chat = [];

  /// The bank tells the name of the other side but not the number, so two people of one name share a chat.
  bool get chatMixed =>
      people.where((p) => p.holder == chatWith?.holder).length > 1;

  /// The answer to a confirmation got lost: the order must be checked before anything else.
  bool unsure = false;

  Period period = Period.thisMonth;
  String? direction;
  List<Txn> statement = [];

  /// Notifications are the latest transactions: the backend has no list of its own yet.
  /// Up to where they were looked at is remembered on this phone.
  String? _seen;
  int newNotices = 0;
  int get unseen {
    final i = recent.indexWhere((t) => t.id == _seen);
    return i < 0 ? recent.length : i;
  }

  DateTime? _away;

  Account? get account =>
      accounts.where((a) => a.id == fromId).firstOrNull ?? accounts.firstOrNull;
  int get weekOut => week.fold(0, (n, t) => n + t.amount);

  /// Money out for each of the last seven days in Myanmar, today last.
  List<int> get weekDays => [
    for (var i = 6; i >= 0; i--)
      week
          .where(
            (t) => isoDay(t.at) == isoDay(now().subtract(Duration(days: i))),
          )
          .fold(0, (n, t) => n + t.amount),
  ];
  int get statementIn =>
      statement.where((t) => t.isIn).fold(0, (n, t) => n + t.amount);
  int get statementOut =>
      statement.where((t) => !t.isIn).fold(0, (n, t) => n + t.amount);
  bool get approved => me?.kyc == KycStatus.approved;
  bool get shouldPoll =>
      screen == Screen.waiting && me?.kyc == KycStatus.needsReview && !locked;
  bool get canGoBack => stack.length > 1 && !busy && !unsure;

  // Helpers ----------------------------------------------------------------

  void _go(Screen s) => stack = [...stack, s];
  void _swap(Screen s) => stack = [...stack.take(stack.length - 1), s];
  void _root(Screen s) => stack = [s];

  /// Back to [s] if it is below, or else on top of the first screen.
  void _backTo(Screen s) {
    final i = stack.lastIndexOf(s);
    stack = i >= 0 ? stack.sublist(0, i + 1) : [stack.first, s];
  }

  /// One action at a time, so a double tap never sends twice.
  Future<void> _run(Future<void> Function() body) async {
    if (busy || scanning) return;
    busy = true;
    msg = null;
    _tell();
    try {
      await body();
    } on ApiError catch (e) {
      await _failed(e);
    } on NetworkError {
      msg = const Msg('net');
    } on Object catch (e, s) {
      // An answer in a shape the guide does not describe, or a mistake of ours: never a frozen screen.
      msg = const Msg('unknown', args: {'id': 'app'});
      onBug?.call(e, s);
    } finally {
      busy = false;
      _tell();
    }
    if (terms == null) await loadTerms();
  }

  Future<void> _failed(ApiError e) async {
    switch (e.code) {
      case 'invalid_token':
        return; // onSignedOut has moved to the sign-in screen already
      case 'account_blocked':
        await api.clearTokens();
        _forget();
        _root(Screen.blocked);
      case 'invalid_registration_token' || 'invalid_reset_token':
        // Ten minutes after the code: begin again with the number.
        otp = null;
        _endScan();
        _regToken = _resetToken = null;
        stack = [Screen.welcome, Screen.phone];
        msg = const Msg('too_late');
      case 'pin_locked':
        pinLock = now().add(Duration(seconds: e.retryAfter ?? 900));
        _pin = null;
        msg = const Msg('pin_locked');
      case 'face_locked':
        faceLock = now().add(Duration(seconds: e.retryAfter ?? 900));
        _endScan();
        msg = const Msg('face_locked');
      case 'rate_limited' || 'otp_too_soon':
        msg = Msg('too_fast', args: {'s': e.retryAfter ?? 60});
      case 'wrong_credentials':
        _pin = null;
        msg = e.attemptsLeft == null
            ? const Msg('wrong_login')
            : Msg('wrong_pin', args: {'n': e.attemptsLeft!});
      case 'insufficient_funds':
        msg = Msg(
          'insufficient_funds',
          args: {'n': money((e.details['balance'] as num?)?.toInt() ?? 0)},
        );
      case 'daily_limit':
        msg = Msg(
          'daily_limit',
          args: {'n': money((e.details['remaining'] as num?)?.toInt() ?? 0)},
        );
      case 'ekyc_unavailable' || 'ekyc_error' || 'engine_unavailable':
        msg = const Msg('busy_service');
      case 'invalid_phone' ||
          'recipient_not_found' ||
          'same_account' ||
          'image_too_large' ||
          'invalid_image' ||
          'image_too_small' ||
          'recipient_unavailable' ||
          'deletion_requested' ||
          'phone_registered':
        msg = Msg(e.code);
      default:
        msg = e.status >= 502
            ? const Msg('busy_service')
            : Msg('unknown', args: {'id': e.requestId ?? e.code});
    }
  }

  /// Goes up when somebody signs out, so that an answer still on its way is thrown away.
  int _epoch = 0;

  void _forget() {
    _epoch++;
    _ask++;
    _checkUntil = null;
    me = null;
    accounts = [];
    recent = [];
    week = [];
    people = [];
    statement = [];
    _pin = _code = _regToken = _resetToken = null;
    otp = null;
    _endScan();
    _dropTerms();
    transfer = null;
    unsure = false;
    locked = false;
    _next = null;
    typed = '';
    look = Look.idle;
    _found = null;
    chatWith = null;
    chat = [];
    photoPath = photoTo = photoName = null;
  }

  void _signedOut() {
    _forget();
    bioReady = false;
    _root(phone == null ? Screen.welcome : Screen.login);
    msg = const Msg('signed_out');
  }

  // Start, lock ------------------------------------------------------------

  Future<void> start() async {
    lang = await store.read('lang') ?? 'en';
    phone = await store.read('phone');
    bioOn = await store.read('bio') == '1';
    _seen = await store.read('seen');
    lastName = await store.read('name');
    lastAccount = await store.read('account');
    templates = Template.read(await store.read('templates'));
    await api.loadTokens();
    await _checkBio();
    _root(phone == null ? Screen.welcome : Screen.login);
    _tell();
  }

  Future<void> _checkBio() async {
    bioHere = await bio.available();
    bioReady = bioOn && api.hasTokens && bioHere;
  }

  Future<void> setLang(String l) async {
    lang = l;
    msg = null;
    await store.write('lang', l);
    _tell();
    if (terms?.lang == l) return;
    _dropTerms();
    await loadTerms();
  }

  Future<void> unlockWithBio() => _run(() async {
    if (!bioReady) {
      // The button is there from the start, as people expect it. This says what is missing.
      msg = Msg(bioOn ? 'bio_first' : 'bio_off');
      return;
    }
    if (!await bio.authenticate('unlock_reason')) {
      msg = const Msg('bio_failed');
      return;
    }
    if (locked) {
      locked = false;
    } else {
      await _enter();
    }
  });

  Future<void> login(String pin) => _run(() async {
    await api.login(phone!, pin);
    pinLock = null;
    if (locked) {
      locked = false;
    } else {
      await _enter();
    }
  });

  /// Signs in on a phone that has not seen this number before.
  Future<void> loginAs(String rawPhone, String pin) => _run(() async {
    final p = normalizePhone(rawPhone);
    if (p == null) {
      msg = const Msg('invalid_phone');
      return;
    }
    await api.login(p, pin);
    pinLock = null;
    await _remember(p);
    await _enter();
  });

  Future<void> _remember(String p) async {
    if (phone != null && phone != p) {
      bioOn = false; // the switch belongs to the number that turned it on
      await store.delete('bio');
      await store.delete('bioAsked');
      _seen = lastName = lastAccount = null;
      templates = [];
      for (final k in ['seen', 'name', 'account', 'templates']) {
        await store.delete(k);
      }
      await _dropKyc();
    }
    phone = p;
    await store.write('phone', p);
  }

  Future<void> _enter() async {
    await _load();
    await _arrive();
  }

  /// Nobody gets in before the bank has approved the card and the face.
  Future<void> _arrive() async {
    if (!approved) return _gate();
    if (!bioOn &&
        await store.read('bioAsked') == null &&
        await bio.available()) {
      await store.write('bioAsked', '1');
      _root(Screen.offerBio);
    } else {
      _inside();
    }
  }

  void _gate() {
    final k = me!.kyc;
    _dropTerms();
    _root(
      k == KycStatus.needsReview || k == KycStatus.rejected
          ? Screen.waiting
          : Screen.consent,
    );
    // Started on another phone: its token was given out only once.
    if (k == KycStatus.inProgress && !canResume) msg = const Msg('kyc_restart');
  }

  void _inside() {
    _root(Screen.home);
    final to = _next;
    _next = null;
    if (to == null || accounts.isEmpty) return;
    to.isEmpty ? _go(Screen.send) : _form(to: to);
  }

  Future<void> answerBio(bool yes) => _run(() async {
    if (yes) await _turnBio(true);
    final m = msg;
    _inside();
    msg = m;
  });

  Future<void> toggleBio() => _run(() => _turnBio(!bioOn));

  Future<void> _turnBio(bool on) async {
    if (on) {
      if (!await bio.available()) {
        msg = const Msg('bio_none');
        return;
      }
      if (!await bio.authenticate('enable_reason')) {
        msg = const Msg('bio_failed');
        return;
      }
    }
    bioOn = on;
    await store.write('bio', on ? '1' : '0');
    await _checkBio();
  }

  void paused() => _away ??= now();

  Future<void> resumed() async {
    final t = _away;
    _away = null;
    if (t == null || me == null || now().difference(t) < lockAfter) return;
    await _checkBio();
    _pin = null;
    _endScan();
    locked = true;
    msg = null;
    _tell();
  }

  void useAnotherNumber() {
    if (busy || scanning) return;
    msg = null;
    pinLock = faceLock = null; // they belong to the number that is left
    _next = null;
    _root(Screen.welcome);
    _tell();
  }

  void back() {
    if (!canGoBack) return;
    msg = null;
    // Steps that are finished are not walked through again.
    final here = screen;
    if (here == Screen.face || here == Screen.facePhoto) _endScan();
    if (here == Screen.facePhoto || here == Screen.pin) {
      if (purpose == Purpose.transfer) _pin = null;
    }
    stack = stack.sublist(0, stack.length - 1);
    _tell();
  }

  void open(Screen s) {
    if (busy || scanning) return;
    msg = null;
    _go(s);
    _tell();
  }

  /// Switches the tab: the stack is never deeper than home and one more.
  Future<void> tab(Screen s) async {
    if (busy || scanning || unsure || !approved) return;
    msg = null;
    stack = s == Screen.home ? [Screen.home] : [Screen.home, s];
    _tell();
    if (s == Screen.home) await refresh();
    if (s == Screen.statement) await loadStatement();
  }

  // Codes ------------------------------------------------------------------

  void askPhone(Purpose p) {
    if (busy || scanning) return;
    if (locked) {
      // Forgot the PIN on the lock screen: what was open is closed.
      _forget();
      bioReady = false;
      _root(Screen.login);
    }
    purpose = p;
    otp = null;
    open(Screen.phone);
  }

  Future<void> sendCode(String rawPhone, {String? pin}) => _run(() async {
    final p = normalizePhone(rawPhone);
    if (p == null) {
      msg = const Msg('invalid_phone');
      return;
    }
    if (pin != null) _pin = pin;
    if (purpose == Purpose.changePhone && _pin == null) {
      _backTo(
        Screen.changePhone,
      ); // the PIN was refused since: ask for it again
      return;
    }
    try {
      otp = await _requestCode(p);
    } on ApiError catch (e) {
      final sent = otp;
      if (e.code == 'otp_too_soon' &&
          sent != null &&
          sent.phone == p &&
          sent.expiresAt.isAfter(now())) {
        // Went back and asked again within a minute: the first code still works.
      } else if (e.code == 'phone_registered' && purpose == Purpose.register) {
        await _remember(p);
        await _checkBio();
        _root(Screen.login);
        msg = const Msg('phone_registered');
        return;
      } else if (e.code == 'phone_not_registered') {
        purpose = Purpose.register;
        msg = const Msg('phone_not_registered');
        return;
      } else {
        if (purpose == Purpose.changePhone &&
            screen == Screen.otp &&
            (e.code == 'pin_locked' || e.code == 'wrong_credentials')) {
          _backTo(Screen.changePhone);
        }
        rethrow;
      }
    }
    if (screen != Screen.otp) _go(Screen.otp);
  });

  Future<OtpTicket> _requestCode(String p) => switch (purpose) {
    Purpose.reset => api.forgotPin(p),
    Purpose.changePhone => api.changePhone(p, _pin!),
    _ => api.register(p),
  };

  Future<void> resend() => sendCode(otp!.phone);

  Future<void> enterCode(String raw) => _run(() async {
    final code = digits(raw);
    try {
      if (purpose == Purpose.changePhone) {
        _code = code;
        if (otp!.faceRequired) {
          // The code is checked together with the scan.
          _endScan();
          _go(Screen.facePhoto);
        } else {
          await _verifyPhone(code);
        }
        return;
      }
      final j = await api.verifyOtp(otp!.phone, code);
      _endScan();
      if (purpose == Purpose.reset) {
        _resetToken = j['reset_token'] as String?;
        _swap(j['face_required'] == true ? Screen.facePhoto : Screen.newPin);
      } else {
        _regToken = j['registration_token'] as String?;
        _swap(Screen.newPin);
      }
    } on ApiError catch (e) {
      if (e.code == 'face_required' && purpose == Purpose.changePhone) {
        // Approved after the code was asked for: the scan is now needed too.
        final t = otp!;
        otp = OtpTicket(t.phone, t.expiresAt, t.resendAt, t.demoOtp, true);
        _code = code;
        _endScan();
        if (screen != Screen.facePhoto) _go(Screen.facePhoto);
        return;
      }
      if (!_codeProblem(e)) rethrow;
    }
  });

  bool _codeProblem(ApiError e) {
    if (e.code == 'otp_wrong') {
      msg = Msg('otp_wrong', args: {'n': e.attemptsLeft ?? 0});
    } else if (e.code == 'otp_expired') {
      final t = otp!;
      otp = OtpTicket(t.phone, now(), t.resendAt, null, t.faceRequired);
      msg = const Msg('otp_expired');
    } else {
      return false;
    }
    if (screen != Screen.otp) _backTo(Screen.otp);
    return true;
  }

  Future<void> setPin(String pin) => _run(() async {
    final p = otp!.phone;
    try {
      if (purpose == Purpose.reset) {
        await api.resetPin(_resetToken!, pin);
      } else {
        await api.createPin(_regToken!, pin);
      }
    } on ApiError catch (e) {
      if (e.code == 'face_required') {
        _swap(Screen.facePhoto);
        return;
      }
      if (e.code == 'phone_registered') {
        await _remember(p);
        _root(Screen.login);
        msg = const Msg('phone_registered');
        return;
      }
      rethrow;
    }
    final wasReset = purpose == Purpose.reset;
    _regToken = _resetToken = null;
    otp = null;
    pinLock = faceLock = null;
    await _remember(p);
    await _enter();
    if (wasReset) msg = const Msg('pin_changed', good: true);
  });

  Future<void> changePin(String current, String next) => _run(() async {
    await api.changePin(current, next);
    pinLock = null;
    _backTo(Screen.profile);
    msg = const Msg('pin_changed', good: true);
  });

  Future<void> _phoneChanged() async {
    final p = otp!.phone;
    phone = p;
    await store.write('phone', p);
    otp = null;
    _pin = _code = null;
    _backTo(Screen.profile);
    msg = const Msg('phone_changed', good: true);
    // Whether this phone stays signed in is up to the server: if not, sign-in shows the new number.
    try {
      await _load();
    } on NetworkError {
      return; // changed all the same
    }
  }

  /// The number and the code go in one request. When its answer is lost, the profile tells whether it worked.
  Future<void> _verifyPhone(
    String code, {
    String? challenge,
    List<Uint8List>? frames,
  }) async {
    final to = otp!.phone;
    try {
      await api.verifyPhone(to, code, challenge: challenge, frames: frames);
    } on NetworkError {
      if ((await api.me()).phone != to) rethrow;
    }
    await _phoneChanged();
  }

  // Face scans ---------------------------------------------------------------

  ScanPace pace;

  /// The person needs a moment to turn, so a hint waits this long.
  static const hintAfter = Duration(milliseconds: 1500);

  /// The challenge dies after two minutes, and the photos still have to be sent.
  static const scanFor = Duration(seconds: 100);

  /// A scan is running: the person is at step [step] of [steps].
  bool scanning = false;
  int step = 0;

  /// The server has seen that step. The person stays like this a moment longer.
  bool holding = false;

  /// That step was done just now.
  bool good = false;

  /// What to tell the person, such as `wrong_way`. Empty: nothing.
  String hint = '';

  /// The photo that passed each step. The last request sends exactly these.
  List<Uint8List> _shots = [];

  /// Goes up when a scan ends, so that whatever is still on its way for it is thrown away.
  int _scan = 0;

  List<String> get steps => scanSteps(challenge?.actions ?? const []);

  /// All photos are there but did not arrive: they can be sent again without another scan.
  bool get canResend =>
      !scanning && challenge != null && _shots.length == steps.length;

  void _endScan() {
    _scan++;
    scanning = holding = good = false;
    step = 0;
    hint = '';
    challenge = null;
    _shots = [];
  }

  /// The camera is gone, or the person left.
  void stopScan([String? why]) {
    if (!scanning) return;
    _endScan();
    msg = why == null ? null : Msg(why);
    _tell();
  }

  /// One whole scan. [grab] takes a photo with the front camera, not mirrored; null when there is none yet.
  /// The next step comes only when the server has seen this one, never by the clock.
  Future<void> scan(Future<Uint8List?> Function() grab) async {
    if (busy || scanning) return;
    await _run(_newChallenge);
    final c = challenge;
    if (c == null || busy) return;
    final n = _scan;
    try {
      if (!await _follow(c, grab, n)) return;
    } on Object catch (e, s) {
      onBug?.call(e, s);
      if (n == _scan) {
        _endScan();
        msg = const Msg('unknown', args: {'id': 'app'});
        _tell();
      }
      return;
    }
    await sendFace();
  }

  Future<void> _newChallenge() async {
    _endScan();
    faceLock = null;
    if (screen == Screen.face)
      return _kyc(() async {
        challenge = await api.kycChallenge(_sid!, _stoken!);
      });
    if (screen != Screen.facePhoto) return;
    try {
      challenge = await switch (purpose) {
        Purpose.reset => api.resetChallenge(_resetToken!),
        Purpose.changePhone => api.phoneChallenge(),
        _ => api.transferChallenge(transfer!.id),
      };
    } on ApiError catch (e) {
      if (e.code == 'face_not_needed') return _withoutFace();
      rethrow;
    }
  }

  /// Goes through the steps. True once there is a good photo of each.
  Future<bool> _follow(
    Challenge c,
    Future<Uint8List?> Function() grab,
    int n,
  ) async {
    final end = now().add(scanFor), total = steps.length;
    var since = now(), lost = 0, slips = 0;
    Uint8List? held;
    DateTime? heldFrom;
    void at(int i) {
      step = i;
      good = holding = false;
      held = heldFrom = null;
      slips = 0;
      hint = '';
      since = now();
      _tell();
    }

    bool stop(Msg m) {
      _endScan();
      msg = m;
      _tell();
      return false;
    }

    scanning = true;
    _shots = [];
    at(0);
    await _wait(pace.read);
    if (n != _scan) return false;
    while (true) {
      if (!now().isBefore(end)) return stop(const Msg('scan_slow'));
      final asked = now();
      var pause = pace.ask, done = false;
      Msg? trouble;
      try {
        final shot = await grab();
        if (n != _scan) return false;
        if (shot == null) {
          trouble = const Msg('cam_error');
        } else {
          final a = await api.faceStep(c.id, step, shot);
          if (n != _scan) return false;
          lost = 0;
          if (a.done) {
            // The newest one: the first is often taken while the head still moves.
            held = shot;
            heldFrom ??= now();
            done = now().difference(heldFrom!) >= pace.hold;
            if (!done && !holding) {
              holding = true;
              hint = '';
              _tell();
            }
          } else if (holding && ++slips > 2) {
            done =
                true; // it is not easy for everybody, and the photo from before is good
          } else {
            final h = a.hint == 'not_yet' || now().difference(since) < hintAfter
                ? ''
                : a.hint;
            heldFrom = null; // moved away too early: once more
            if (holding || h != hint) {
              holding = false;
              hint = h;
              _tell();
            }
          }
        }
      } on NetworkError {
        trouble = const Msg('net');
      } on ApiError catch (e) {
        if (n != _scan) return false;
        switch (e.code) {
          case 'challenge_invalid':
            return stop(const Msg('challenge_invalid'));
          case 'bad_step' when held != null:
            done = true; // it does not want to hear of this step again
          case 'bad_step':
            // The server has not seen the steps before this one: begin again with looking straight.
            trouble = const Msg('challenge_invalid');
            _shots = [];
            at(0);
          case 'rate_limited':
            trouble = Msg('too_fast', args: {'s': e.retryAfter ?? 60});
            pause = pace.ask * 3 * (e.retryAfter ?? 1).clamp(1, 20);
          case 'invalid_image':
            trouble = const Msg('invalid_image');
          default:
            trouble = e.status >= 500
                ? const Msg('busy_service')
                : Msg('unknown', args: {'id': e.requestId ?? e.code});
        }
      }
      if (n != _scan) return false;
      if (done) {
        _shots.add(held!);
        good = true;
        holding = false;
        hint = '';
        if (step + 1 == total) {
          scanning = false;
          return true;
        }
        _tell();
        await _wait(pace.good);
        if (n != _scan) return false;
        at(step + 1);
        await _wait(pace.read);
        if (n != _scan) return false;
        continue;
      }
      if (trouble != null) {
        if (++lost > 5) return stop(trouble);
        if (pause == pace.ask) pause = pace.ask * 2;
      }
      // Counted from the question, so that a slow answer does not make the wait longer.
      await _wait(pause - now().difference(asked));
      if (n != _scan) return false;
    }
  }

  static Future<void> _wait(Duration d) =>
      d > Duration.zero ? Future<void>.delayed(d) : Future<void>.value();

  /// The photos are with the server, which looks at all of them again.
  bool judging = false;

  /// Sends the photos of the scan, also after a lost connection.
  Future<void> sendFace() async {
    if (busy || !canResend) return;
    judging = true;
    good = false;
    await _run(() => _sendFace(challenge!, _shots));
    judging = false;
  }

  Future<void> _sendFace(Challenge c, List<Uint8List> all) async {
    if (screen == Screen.face) return _kyc(() => _sendKycFace(c, all));
    _endScan(); // answered once, right or wrong
    try {
      switch (purpose) {
        case Purpose.reset:
          await api.resetFace(_resetToken!, c.id, all);
          _swap(Screen.newPin);
        case Purpose.changePhone:
          await _verifyPhone(_code!, challenge: c.id, frames: all);
        default:
          await _confirm(all, challengeId: c.id);
      }
    } on ApiError catch (e) {
      if (_faceProblem(e) || _codeProblem(e)) return;
      rethrow;
    }
  }

  Future<void> _sendKycFace(Challenge c, List<Uint8List> all) async {
    final FaceResult r;
    try {
      r = await api.kycFace(_sid!, _stoken!, c.id, all);
    } on ApiError catch (e) {
      // Too many requests, or a fault at the server: the same photos may go once more.
      if (e.status < 500 && e.code != 'rate_limited') _endScan();
      rethrow;
    }
    _endScan();
    faceLeft = r.left;
    if (r.passed || (r.problem == 'not_verified' && r.left <= 0)) {
      missing.remove('face');
      _kycStep();
      if (!r.passed) msg = const Msg('face_human');
    } else {
      msg = r.problem == 'not_verified'
          ? Msg('p_not_verified', args: {'n': r.left})
          : Msg('p_${r.problem}');
    }
  }

  Future<void> _withoutFace() async {
    switch (purpose) {
      case Purpose.reset:
        _swap(Screen.newPin);
      case Purpose.changePhone:
        await _verifyPhone(_code!);
      default:
        await _confirm(null);
    }
  }

  bool _faceProblem(ApiError e) {
    if (e.code == 'challenge_invalid') {
      msg = const Msg('challenge_invalid');
      return true;
    }
    if (e.code != 'face_not_verified') return false;
    final p = '${e.details['problem'] ?? 'not_verified'}';
    msg = p == 'not_verified'
        ? Msg('p_not_owner', args: {'n': e.attemptsLeft ?? 0})
        : Msg('p_$p');
    return true;
  }

  // Home -------------------------------------------------------------------

  Future<void> refresh() => _run(() async {
    await _load();
    if (!approved && stack.first == Screen.home)
      _gate(); // taken back by the bank
  });

  Future<void> _load() async {
    final epoch = _epoch, m = await api.me();
    if (epoch != _epoch) return;
    if (m.phone != phone) {
      phone = m.phone;
      await store.write('phone', m.phone);
    }
    if (m.kyc == KycStatus.approved) {
      final all = await Future.wait([api.accounts(), api.people()]);
      if (epoch != _epoch) return;
      accounts = all[0] as List<Account>;
      people = all[1] as List<Person>;
      final a = account;
      if (a != null) {
        final t = await Future.wait([
          api.transactions(a.id, limit: 20),
          api.transactions(
            a.id,
            limit: 100,
            direction: 'out',
            from: isoDay(now().subtract(const Duration(days: 6))),
          ),
        ]);
        if (epoch != _epoch) return;
        recent = t[0];
        week = t[1];
      }
      if (_stoken != null) await _dropKyc();
      await _keep(m.fullName, a?.number);
    } else {
      accounts = [];
      recent = [];
      week = [];
      people = [];
      if (m.kyc != KycStatus.inProgress) {
        if (_stoken != null) await _dropKyc();
      } else if (_stoken == null) {
        _sid = await store.read('kycId');
        _stoken = await store.read('kycToken');
        reviewed = await store.read('kycReviewed') == '1';
      }
    }
    if (epoch != _epoch) return;
    me = m;
  }

  Future<void> _keep(String? name, String? number) async {
    if (name != null && name != lastName)
      await store.write('name', lastName = name);
    if (number != null && number != lastAccount)
      await store.write('account', lastAccount = number);
  }

  // eKYC -------------------------------------------------------------------

  /// The session is still on this phone, so the check goes on where it stopped.
  bool get canResume => _sid != null && _stoken != null;

  /// "Go on", or "Do it again" after a refusal.
  Future<void> openKyc() async {
    if (busy || approved || me == null || me!.kyc == KycStatus.needsReview)
      return;
    if (!canResume) {
      _dropTerms();
      if (screen != Screen.consent) open(Screen.consent);
      return loadTerms();
    }
    await _run(
      () => _kyc(() async {
        _readSession(await api.session(_sid!, _stoken!));
        _kycStep();
      }),
    );
  }

  /// What to agree to before the check. Null while it loads, and when it did not come.
  Terms? terms;
  bool termsLoading = false;
  int _termsAsk = 0;

  void _dropTerms() {
    _termsAsk++;
    termsLoading = false;
    terms = null;
  }

  /// Asked each time the screen comes up: the bank may have changed the text since.
  /// [again]: the person pressed the button for it, so the old message goes.
  Future<void> loadTerms({bool again = false}) async {
    if (screen != Screen.consent || canResume || termsLoading && terms == null)
      return;
    _dropTerms();
    final n = _termsAsk;
    termsLoading = true;
    if (again) msg = null;
    _tell();
    Terms? t;
    ApiError? bad;
    try {
      t = await api.terms(lang);
    } on NetworkError {
      if (n == _termsAsk) msg = const Msg('net');
    } on ApiError catch (e) {
      bad = e;
    } on Object catch (e, s) {
      onBug?.call(e, s);
    }
    if (n != _termsAsk) return;
    termsLoading = false;
    terms = t;
    if (bad != null) await _failed(bad);
    _tell();
  }

  /// [agreed]: the box under the text was ticked. It is not needed when the person agreed to this version before.
  Future<void> beginKyc({bool agreed = false}) => _run(() async {
    final t = terms;
    if (t == null || t.due && !agreed) return;
    try {
      if (t.due) await api.agree(t);
      final j = await api.openKyc();
      _sid = '${j['session_id']}';
      _stoken = '${j['session_token']}';
      kycUntil = DateTime.parse('${j['expires_at']}');
    } on ApiError catch (e) {
      if (e.code == 'consent_outdated' || e.code == 'consent_required') {
        _dropTerms(); // changed just now: the new text is loaded and shown
        msg = const Msg('consent_new');
        return;
      }
      if (e.code != 'kyc_not_needed') rethrow;
      await _enter();
      return;
    }
    fields = {};
    missing = {'document_front', 'document_back', 'face'};
    reviewed = false;
    faceLeft = 3;
    _endScan();
    _dropTerms();
    await store.write('kycId', _sid!);
    await store.write('kycToken', _stoken!);
    await store.write('kycReviewed', '0');
    _kycStep();
  });

  void _readSession(Json j) {
    fields = kycFields(j['fields']);
    missing = {for (final m in j['missing_steps'] as List? ?? const []) '$m'};
    kycUntil = DateTime.tryParse('${j['expires_at']}') ?? kycUntil;
  }

  Screen get _nextStep => missing.contains('document_front')
      ? Screen.cardFront
      : missing.contains('document_back')
      ? Screen.cardBack
      : !reviewed
      ? Screen.review
      : missing.contains('face')
      ? Screen.face
      : Screen.ready;

  void _kycStep() => stack = [Screen.consent, _nextStep];

  Future<void> _dropKyc() async {
    _sid = _stoken = null;
    for (final k in ['kycId', 'kycToken', 'kycReviewed']) {
      await store.delete(k);
    }
  }

  /// Runs a step of the session, and deals with a session that is over.
  Future<void> _kyc(Future<void> Function() body) async {
    try {
      await body();
    } on ApiError catch (e) {
      switch (e.code) {
        case 'session_expired' ||
            'invalid_session_token' ||
            'session_not_found':
          await _dropKyc();
          _endScan();
          _dropTerms();
          _root(Screen.consent);
          msg = const Msg('kyc_restart');
        case 'session_closed':
          await _sent();
        case 'document_missing':
          _readSession(await api.session(_sid!, _stoken!));
          _kycStep();
        case 'steps_missing':
          missing = {
            for (final m in e.details['missing_steps'] as List? ?? const [])
              '$m',
          };
          _kycStep();
          msg = const Msg('steps_missing');
        case 'challenge_invalid':
          _endScan();
          // Sent before, and the answer got lost: the session knows whether that scan passed.
          _readSession(await api.session(_sid!, _stoken!));
          if (screen == Screen.face && !missing.contains('face')) {
            _kycStep();
          } else {
            msg = const Msg('challenge_invalid');
          }
        default:
          rethrow;
      }
    }
  }

  Future<void> sendCard(Uint8List image) => _run(
    () => _kyc(() async {
      final front = screen == Screen.cardFront;
      final j = await api.document(
        _sid!,
        _stoken!,
        front ? 'front' : 'back',
        image,
      );
      // A refused photo is a 200 as well.
      if (j['accepted'] != true) {
        msg = Msg('p_${j['problem']}');
        return;
      }
      fields = {...fields, ...kycFields(j['fields'])};
      missing.remove(front ? 'document_front' : 'document_back');
      if (front) missing.add('face'); // a new front means a new face scan
      reviewed = false;
      await store.write('kycReviewed', '0');
      _kycStep();
    }),
  );

  void retake({required bool front}) {
    if (busy) return;
    msg = null;
    _go(front ? Screen.cardFront : Screen.cardBack);
    _tell();
  }

  /// Both sides once more, when the face did not fit the card: it may be the card of somebody else.
  void retakeCard() {
    if (busy || scanning || screen != Screen.face) return;
    _endScan();
    msg = null;
    missing = {...missing, 'document_front', 'document_back'};
    _kycStep();
    _tell();
  }

  /// Sends only what differs, or nothing at all.
  Future<void> confirmFields(Map<String, String> typed) => _run(
    () => _kyc(() async {
      final changed = {
        for (final e in typed.entries)
          if (fields.containsKey(e.key) &&
              e.value.trim() != fields[e.key]!.value)
            e.key: e.value.trim(),
      };
      if (changed.values.any((v) => v.isEmpty)) {
        msg = const Msg('field_empty');
        return;
      }
      if (changed.isNotEmpty)
        _readSession(await api.editFields(_sid!, _stoken!, changed));
      reviewed = true;
      await store.write('kycReviewed', '1');
      _kycStep();
    }),
  );

  Future<void> submitKyc() => _run(
    () => _kyc(() async {
      await api.submitKyc(_sid!, _stoken!);
      await _sent();
    }),
  );

  Future<void> _sent() async {
    await _dropKyc();
    _checkUntil = now().add(checkFor);
    await _enter();
    if (approved) msg = const Msg('kyc_ok', good: true);
  }

  /// Asked every two seconds while [checking], every ten on the waiting screen, and when the app comes back.
  Future<void> poll() async {
    if (busy || !shouldPoll) return;
    if (_checkUntil != null && !now().isBefore(_checkUntil!)) {
      _checkUntil = null; // not decided by itself: a person looks at it
      _tell();
    }
    try {
      final s = KycStatus.of((await api.kyc())['status']);
      if (s == KycStatus.needsReview || busy) return;
      await _run(() async {
        await _enter();
        if (approved) msg = const Msg('kyc_ok', good: true);
      });
    } on NetworkError {
      return; // the next round asks again
    } on ApiError {
      _tell();
    }
  }

  /// "Check again" on the waiting screen.
  Future<void> recheck() => _run(() async {
    if (screen == Screen.waiting) await _enter();
  });

  // Transfers --------------------------------------------------------------

  /// The transfer home, or straight to the form of somebody.
  void openTransfer({Person? to}) {
    if (busy || unsure || !approved) return;
    if (accounts.isEmpty) {
      refresh();
      return;
    }
    msg = null;
    if (to != null) {
      _form(to: to.number);
    } else {
      stack = const [Screen.home, Screen.send];
    }
    _tell();
  }

  void openForm({
    String to = '',
    SendBy by = SendBy.account,
    int amount = 0,
    String note = '',
    bool template = false,
  }) {
    if (busy || unsure || !approved || accounts.isEmpty) return;
    msg = null;
    _form(to: to, by: by, amount: amount, note: note, template: template);
    _tell();
  }

  void _form({
    String to = '',
    SendBy by = SendBy.account,
    int amount = 0,
    String note = '',
    bool template = false,
  }) {
    transfer = null;
    formNo++;
    this.by = by;
    this.amount = amount;
    this.note = note;
    bank = banks.first;
    asTemplate = template;
    save = false;
    nickname = '';
    fromId ??= accounts.firstOrNull?.id;
    // It takes the place of the form or the camera it was opened from.
    const over = {Screen.transfer, Screen.qr, Screen.qrMine, Screen.qrPhoto};
    final i = stack.indexWhere(over.contains);
    stack = [...i < 0 ? stack : stack.sublist(0, i), Screen.transfer];
    typed = _cut(to);
    unawaited(_lookUp());
  }

  /// The most digits that the number box takes.
  int get maxDigits => switch (by) {
    SendBy.account => accountDigits,
    SendBy.phone => 12,
    SendBy.card => 16,
  };

  String _cut(String raw) {
    final d = digits(raw);
    return d.length > maxDigits ? d.substring(0, maxDigits) : d;
  }

  bool get _whole => switch (by) {
    SendBy.account => typed.length == accountDigits,
    SendBy.phone => normalizePhone(typed) != null,
    SendBy.card => typed.length == 16,
  };

  /// Each change of the number box. The name comes by itself once the number is whole.
  Future<void> typeNumber(String raw) async {
    final d = _cut(raw);
    if (d == typed) return;
    typed = d;
    msg = null;
    await _lookUp();
  }

  /// "Try again" after a lookup without an answer.
  Future<void> lookAgain() => _lookUp();

  void pickBank(String b) {
    if (busy || !banks.contains(b)) return;
    bank = b;
    unawaited(_lookUp());
  }

  int _ask = 0;
  Future<void> _lookUp() async {
    final turn = ++_ask, find = finder;
    void end(Look l, [Found? f]) {
      if (turn != _ask) return;
      look = l;
      _found = f;
      _tell();
    }

    if (!_whole) return end(Look.idle);
    if (by == SendBy.account) {
      if (typed == myNumber) return end(Look.own);
      final p = people.where((p) => p.number == typed).firstOrNull;
      final t = templates.where((t) => t.number == typed).firstOrNull;
      final name = p?.holder ?? t?.holder;
      if (name != null) return end(Look.found, (number: typed, name: name));
      if (find == null) return end(Look.later);
    }
    if (find == null) return end(Look.failed);
    end(Look.busy);
    if (lookPause > Duration.zero) await Future<void>.delayed(lookPause);
    if (turn != _ask) return;
    try {
      final f = await find(by, typed);
      end(
        f == null
            ? Look.missing
            : (f.number == myNumber ? Look.own : Look.found),
        f,
      );
    } on Object {
      // An account number can go on without a name: the server tells it with the order.
      end(by == SendBy.account ? Look.later : Look.failed);
    }
  }

  /// "Continue" on the form.
  Future<void> sendForm(int value, String text) async {
    if (!toReady) return;
    await createTransfer(_found?.number ?? typed, value, text);
    final bad = switch (msg?.key) {
      'recipient_not_found' => Look.missing,
      'same_account' => Look.own,
      _ => null,
    };
    if (bad == null || screen != Screen.transfer) return;
    // Said beside the number, where the name would be.
    look = bad;
    _found = null;
    msg = null;
    _tell();
  }

  bool get alreadySaved => people.any((p) => p.number == toNumber);

  Future<void> createTransfer(String rawNumber, int value, String text) =>
      _run(() async {
        if (screen == Screen.chat) {
          // Nothing chosen on a form earlier goes along.
          by = SendBy.account;
          bank = banks.first;
          save = asTemplate = false;
        }
        toNumber = digits(rawNumber);
        amount = value;
        note = text.trim();
        if (toNumber.isEmpty) {
          msg = const Msg('need_account');
        } else if (amount <= 0) {
          msg = const Msg('need_amount');
        } else if (note.length > 140) {
          msg = const Msg('note_long');
        } else {
          transfer = await api.createTransfer(
            account!.id,
            toNumber,
            amount,
            note,
          );
          purpose = Purpose.transfer;
          _go(Screen.confirm);
        }
      });

  void setSave(bool on, [String name = '']) {
    save = on;
    nickname = name;
    _tell();
  }

  void setTemplate(bool on) {
    asTemplate = on;
    _tell();
  }

  void askPin() {
    if (busy || unsure) return;
    if (!transfer!.expiresAt.isAfter(now())) {
      _expired();
      _tell();
      return;
    }
    open(Screen.pin);
  }

  Future<void> enterPin(String pin) => _run(() async {
    _pin = pin;
    if (transfer!.needsFace) {
      _endScan();
      _go(Screen.facePhoto);
    } else {
      await _confirm(null);
    }
  });

  void _expired() {
    transfer = null;
    _pin = null;
    _endScan();
    unsure = false;
    _undo();
    msg = const Msg('transfer_expired');
  }

  /// Back to where the order was written: the form, or the chat.
  void _undo() {
    final i = stack.indexOf(Screen.confirm);
    if (i > 0) stack = stack.sublist(0, i);
  }

  Future<void> _confirm(List<Uint8List>? frames, {String? challengeId}) async {
    final pin = _pin;
    if (pin == null) {
      _backTo(
        Screen.pin,
      ); // the app was locked, or the PIN refused, in the meantime
      return;
    }
    try {
      transfer = await api.confirmTransfer(
        transfer!.id,
        pin,
        challenge: challengeId,
        frames: frames,
      );
      await _paid();
    } on NetworkError {
      await _check();
    } on ApiError catch (e) {
      // A gateway or server fault says nothing about the money.
      if (e.status >= 500 &&
          !e.code.startsWith('ekyc') &&
          !e.code.startsWith('engine'))
        return _check();
      switch (e.code) {
        case 'wrong_credentials' || 'pin_locked':
          await _failed(e);
          _backTo(Screen.pin);
        case 'face_required':
          _endScan();
          if (screen != Screen.facePhoto) _go(Screen.facePhoto);
        case 'transfer_expired':
          _expired();
        case 'insufficient_funds' || 'daily_limit':
          await _failed(e);
          transfer = null;
          _pin = null;
          _undo();
        default:
          rethrow;
      }
    }
  }

  /// No answer to the confirmation: look at the order before trying again.
  Future<void> _check() async {
    _endScan();
    unsure = true;
    _backTo(Screen.confirm);
    try {
      final t = await api.transfer(transfer!.id);
      unsure = false;
      if (t.status == 'completed') {
        transfer = t;
        await _paid();
      } else if (t.status == 'expired') {
        _expired();
      } else {
        _pin = null;
        msg = const Msg('not_sent');
      }
    } on NetworkError {
      msg = const Msg('unsure');
    } on ApiError catch (e) {
      if (e.status < 500) rethrow;
      msg = const Msg('unsure');
    }
  }

  Future<void> checkTransfer() => _run(_check);

  Future<void> _paid() async {
    unsure = false;
    _pin = null;
    _endScan();
    stack = [Screen.home, Screen.done];
    if (save && !alreadySaved) {
      try {
        await api.savePerson(toNumber, nickname.trim());
      } on Object {
        msg = const Msg('not_saved'); // the money has moved all the same
      }
    }
    if (asTemplate) await _keepTemplate(transfer!);
    try {
      await _load();
    } on Object {
      return; // the new balance shows on the next visit
    }
  }

  // Templates, chat -----------------------------------------------------------

  Future<void> _keepTemplate(Transfer t) async {
    final p = people.where((p) => p.number == t.to).firstOrNull;
    final one = Template(
      name: t.note.isEmpty ? (p?.label ?? t.toName) : t.note,
      number: t.to,
      holder: t.toName,
      amount: t.amount,
      note: t.note,
    );
    templates = [
      one,
      ...templates.where((x) => x.id != one.id),
    ].take(50).toList();
    await _writeTemplates();
  }

  Future<void> _writeTemplates() =>
      store.write('templates', jsonEncode([for (final t in templates) t.json]));

  void useTemplate(Template t) =>
      openForm(to: t.number, amount: t.amount, note: t.note);

  Future<void> removeTemplate(Template t) async {
    templates = templates.where((x) => x.id != t.id).toList();
    _tell();
    await _writeTemplates();
  }

  /// Saved people whose name or number holds [q].
  List<Person> findPeople(String q) {
    final s = q.trim().toLowerCase(), d = digits(q);
    if (s.isEmpty) return people;
    return [
      for (final p in people)
        if (p.label.toLowerCase().contains(s) ||
            p.holder.toLowerCase().contains(s) ||
            (d.length == s.length && p.number.contains(d)))
          p,
    ];
  }

  /// The latest transfer with somebody, by name, among what is loaded for the home screen.
  Txn? lastWith(Person p) =>
      recent.where((t) => t.counterparty == p.holder).firstOrNull ??
      week.where((t) => t.counterparty == p.holder).firstOrNull;

  Future<void> openChat(Person p) async {
    if (busy || unsure || !approved || account == null) return;
    chatWith = p;
    chat = [
      for (final t in recent)
        if (t.counterparty == p.holder) t,
    ];
    save = asTemplate = false;
    amount = 0;
    note = '';
    open(Screen.chat);
    await loadChat();
  }

  Future<void> loadChat() => _run(() async {
    final p = chatWith, a = account;
    if (p == null || a == null) return;
    final rows = await api.transactions(a.id, limit: 100);
    if (chatWith?.id != p.id) return;
    chat = [
      for (final t in rows)
        if (t.counterparty == p.holder) t,
    ];
  });

  // QR -----------------------------------------------------------------------

  /// The number behind "My QR", also before signing in.
  String? get myNumber => account?.number ?? lastAccount;
  String? get myName => me?.fullName ?? lastName;

  void openQr({required bool mine}) {
    if (busy || unsure) return;
    msg = null;
    final s = mine ? Screen.qrMine : Screen.qr;
    stack.contains(s) ? _backTo(s) : _go(s);
    _tell();
  }

  /// A code that the camera has read. True when it was a good one, so that the camera can stop.
  bool scanned(String raw) {
    if (busy || locked || screen != Screen.qr) return false;
    final to = accountInQr(raw),
        bad = to == null
            ? 'qr_unknown'
            : (to == myNumber ? 'same_account' : null);
    if (bad != null) {
      if (msg?.key != bad) {
        msg = Msg(bad);
        _tell();
      }
      return false;
    }
    _payTo(to!);
    return true;
  }

  /// A photo chosen from the gallery, with the codes found in it.
  Future<void> showPhoto(String path, Iterable<String> codes) async {
    if (busy || locked || (screen != Screen.qr && screen != Screen.qrPhoto))
      return;
    photoPath = path;
    photoTo = photoName = null;
    photoBad = 'photo_none';
    for (final n in codes.map(accountInQr).nonNulls) {
      if (n == myNumber) {
        photoBad = 'same_account';
      } else {
        photoTo ??= n;
      }
    }
    msg = null;
    final to = photoTo, find = finder;
    photoName = people.where((p) => p.number == to).firstOrNull?.label;
    if (screen != Screen.qrPhoto) _go(Screen.qrPhoto);
    _tell();
    // Names are for people who are signed in.
    if (to == null || photoName != null || find == null || !approved) return;
    try {
      final f = await find(SendBy.account, to);
      if (photoPath != path || f == null) return;
      photoName = f.name;
      _tell();
    } on Object {
      return; // the number shows instead
    }
  }

  void usePhoto() {
    final to = photoTo;
    if (busy || locked || to == null || screen != Screen.qrPhoto) return;
    _payTo(to);
  }

  void _payTo(String to) {
    msg = null;
    if (approved && accounts.isNotEmpty) {
      _form(to: to);
    } else {
      final i = stack.indexWhere(
        const {Screen.qr, Screen.qrMine, Screen.qrPhoto}.contains,
      );
      stack = stack.sublist(0, i);
      _next = to;
      msg = const Msg('qr_sign_in', good: true);
    }
    _tell();
  }

  /// "Transfer" on the sign-in screen.
  void transferAfterSignIn() {
    if (busy || screen != Screen.login) return;
    _next = '';
    msg = const Msg('next_sign_in', good: true);
    _tell();
  }

  // Saved people, statement --------------------------------------------------

  Future<void> addPerson(String number, String name) => _run(() async {
    final n = digits(number);
    if (n.isEmpty) {
      msg = const Msg('need_account');
      return;
    }
    final p = await api.savePerson(n, name.trim());
    people = await api.people();
    msg = Msg('saved', args: {'name': p.label}, good: true);
  });

  Future<void> removePerson(Person p) => _run(() async {
    try {
      await api.deletePerson(p.id);
    } on ApiError catch (e) {
      if (e.code != 'beneficiary_not_found') rethrow; // gone already
    }
    people = await api.people();
  });

  Future<void> showPeriod(Period p) {
    period = p;
    return loadStatement();
  }

  Future<void> showDirection(String? d) {
    direction = d;
    return loadStatement();
  }

  Future<void> loadStatement() => _run(() async {
    final a = account;
    if (a == null) {
      statement = [];
      return;
    }
    final t = now().toUtc().add(myanmarOffset);
    final (from, to) = switch (period) {
      Period.thisMonth => ('${t.year}-${two(t.month)}-01', null),
      Period.lastMonth => _lastMonth(t),
      Period.all => (null, null),
    };
    final rows = <Txn>[];
    while (rows.length < 2000) {
      final page = await api.transactions(
        a.id,
        limit: 100,
        offset: rows.length,
        from: from,
        to: to,
        direction: direction,
      );
      rows.addAll(page);
      if (page.length < 100) break;
    }
    statement = rows;
  });

  static (String, String) _lastMonth(DateTime t) {
    final last = DateTime.utc(t.year, t.month, 0);
    final m = '${last.year}-${two(last.month)}';
    return ('$m-01', '$m-${two(last.day)}');
  }

  // Notifications ----------------------------------------------------------

  Future<void> openNotices() async {
    if (busy || unsure || !approved) return;
    open(Screen.notices);
    await _markSeen();
  }

  Future<void> refreshNotices() => _run(() async {
    await _load();
    await _markSeen();
  });

  Future<void> _markSeen() async {
    newNotices = unseen;
    final last = recent.firstOrNull?.id;
    if (last != null && last != _seen) {
      _seen = last;
      await store.write('seen', last);
    }
    _tell();
  }

  // Profile ----------------------------------------------------------------

  void openChangePhone() {
    if (busy || unsure || !approved) return;
    purpose = Purpose.changePhone;
    otp = null;
    open(Screen.changePhone);
  }

  Future<void> logout({bool everywhere = false}) => _run(() async {
    try {
      await api.logout(everywhere: everywhere);
    } on NetworkError {
      if (everywhere)
        rethrow; // the other phones are still signed in, so say so
    } on ApiError catch (e) {
      if (e.code != 'invalid_token') rethrow;
    }
    await api.clearTokens();
    _forget();
    bioReady = false;
    _root(Screen.login);
    msg = everywhere ? const Msg('signed_out_all', good: true) : null;
  });
}

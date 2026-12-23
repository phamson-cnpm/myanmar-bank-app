import 'dart:async';

import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';

import 'kyc.dart';
import 'money.dart';
import 'notices.dart';
import 'parts.dart';
import 'profile.dart';
import 'qr.dart';
import 'scan.dart';
import 'send.dart';
import 'sign_in.dart';

class BankApp extends StatefulWidget {
  const BankApp({super.key, required this.flow, this.mock});
  final AppFlow flow;

  /// Only in demo mode.
  final MockServer? mock;

  @override
  State<BankApp> createState() => _BankAppState();
}

class _BankAppState extends State<BankApp> with WidgetsBindingObserver {
  late final Bank _bank = Bank(widget.flow);
  final _nav = GlobalKey<NavigatorState>();
  late final Timer _clock;
  bool _covered = false;
  int _waited = 0, _beat = 0;

  AppFlow get _f => widget.flow;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
  }

  @override
  void dispose() {
    _clock.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _bank.dispose();
    super.dispose();
  }

  /// There is no push message yet, so the app asks: every two seconds just after sending, then every ten.
  Future<void> _tick() async {
    if (_covered) return;
    _beat++;
    final waiting = widget.mock?.waitingPhone();
    _waited = waiting == null ? 0 : _waited + 1;
    // The demo has no staff, so what needs a person is approved after 30 seconds.
    if (_waited >= 15) widget.mock!.review(waiting!, approve: true);
    if (_f.checking || _beat % 5 == 0) await _f.poll();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Hides the balance in the list of open apps.
    setState(() => _covered = state != AppLifecycleState.resumed);
    if (state == AppLifecycleState.paused) _f.paused();
    if (state == AppLifecycleState.resumed) unawaited(_f.resumed().then((_) => _f.poll()));
  }

  @override
  Widget build(BuildContext context) => BankScope(
    notifier: _bank,
    child: MaterialApp(
      title: 'Demo Bank',
      debugShowCheckedModeBanner: false,
      theme: bankTheme,
      builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
      home: Builder(builder: _home),
    ),
  );

  Widget _home(BuildContext context) {
    final f = context.f;
    return Stack(
      children: [
        NavigatorPopHandler<void>(
          onPopWithResult: (_) => _nav.currentState?.maybePop(),
          child: Navigator(
            key: _nav,
            pages: [for (final (i, s) in f.stack.indexed) _page(f, s, first: i == 0)],
            onDidRemovePage: (page) {
              // Swiped back: the flow still has the screen. When the flow removed it, this does nothing.
              if (f.stack.length > 1 && page.key == _keyOf(f, f.stack.last)) f.back();
            },
          ),
        ),
        if (f.locked) const Positioned.fill(key: ValueKey('lock'), child: LoginScreen(lock: true)),
        if (_covered)
          const Positioned.fill(
            key: ValueKey('cover'),
            child: Material(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: C.card),
                child: Center(child: Brand(light: true)),
              ),
            ),
          ),
      ],
    );
  }

  static LocalKey _keyOf(AppFlow f, Screen s) => switch (s) {
    // The two sides of the card share one screen, so that the camera stays open in between.
    Screen.cardBack => const ValueKey(Screen.cardFront),
    // A new form gets new text boxes.
    Screen.transfer => ValueKey((s, f.formNo)),
    _ => ValueKey(s),
  };

  static const _tabs = {Screen.home, Screen.statement, Screen.people, Screen.profile};

  Page<void> _page(AppFlow f, Screen s, {required bool first}) {
    final child = _screen(f, s);
    final key = _keyOf(f, s);
    if (first || _tabs.contains(s)) return _StillPage(key: key, canPop: first || f.canGoBack, child: child);
    if (s == Screen.confirm) return _SheetPage(key: key, canPop: f.canGoBack, child: child);
    return MaterialPage<void>(key: key, canPop: f.canGoBack, child: child);
  }

  Widget _screen(AppFlow f, Screen s) => switch (s) {
    Screen.splash => const ColoredBox(color: C.bg),
    Screen.welcome => const WelcomeScreen(),
    Screen.phone => const PhoneScreen(),
    Screen.otp => const OtpScreen(),
    Screen.newPin => const NewPinScreen(),
    Screen.login => const LoginScreen(),
    Screen.offerBio => const OfferBioScreen(),
    Screen.blocked => const BlockedScreen(),
    Screen.home => const HomeScreen(),
    Screen.consent => const ConsentScreen(),
    Screen.cardFront || Screen.cardBack => const CardScreen(),
    Screen.review => ReviewScreen(key: ObjectKey(f.fields)), // new readings, new text boxes
    Screen.faceVideo => const ScanScreen(video: true),
    Screen.facePhoto => const ScanScreen(video: false),
    Screen.ready => const ReadyScreen(),
    Screen.waiting => const WaitingScreen(),
    Screen.statement => const StatementScreen(),
    Screen.transfer => const TransferScreen(),
    Screen.send => const SendScreen(),
    Screen.chat => const ChatScreen(),
    Screen.templates => const TemplatesScreen(),
    Screen.confirm => const ConfirmSheet(),
    Screen.pin => const PinScreen(),
    Screen.done => const DoneScreen(),
    Screen.people => const PeopleScreen(),
    Screen.profile => const ProfileScreen(),
    Screen.details => const DetailsScreen(),
    Screen.notices => const NoticesScreen(),
    Screen.qr => QrScreen(demo: widget.mock != null),
    Screen.qrMine => const MyQrScreen(),
    Screen.qrPhoto => const QrPhotoScreen(),
    Screen.changePin => const ChangePinScreen(),
    Screen.changePhone => const ChangePhoneScreen(),
  };
}

/// Changes at once, as tabs do.
class _StillPage extends Page<void> {
  const _StillPage({super.key, super.canPop, required this.child});
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => (ModalRoute.of(context)!.settings as _StillPage).child,
  );
}

/// Slides up over the screen below, which stays in view behind it.
class _SheetPage extends Page<void> {
  const _SheetPage({super.key, super.canPop, required this.child});
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    opaque: false,
    barrierColor: const Color(0x801F1613),
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, _, _) => (ModalRoute.of(context)!.settings as _SheetPage).child,
    transitionsBuilder: (context, animation, _, child) => SlideTransition(
      position: animation.drive(
        Tween(begin: const Offset(0, 1), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic)),
      ),
      child: child,
    ),
  );
}

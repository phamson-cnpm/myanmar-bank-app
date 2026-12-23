import 'package:bank_core/bank_core.dart';
import 'package:bank_core/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'device.dart';
import 'shell.dart';

/// flutter run --dart-define=DEMO=true                 plays the backend inside the app
/// flutter run --dart-define=API=https://other.host    uses another server
const _demo = bool.fromEnvironment('DEMO');
const _api = String.fromEnvironment('API', defaultValue: 'https://ekycmm.metatekvn.com');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await sweepScans();

  final mock = _demo
      ? (MockServer(delay: const Duration(milliseconds: 350), autoApprove: const Duration(seconds: 3))
          ..stepAsks = 5
          // Only a look at the camera for a large transfer, as banks do it. The backend still asks for three moves there.
          ..payMoves = const [])
      : null;
  late final AppFlow flow;
  flow = AppFlow(
    net: mock ?? HttpTransport(Uri.parse(_api)),
    store: mock == null ? await PhoneStore.open() : MemoryStore(),
    bio: PhoneBiometrics((key) => text(flow.lang, key)),
    now: mock == null ? null : () => mock.now,
    // The demo finds a name by account, phone or card number, and lists other banks. The backend can do neither yet.
    // Once it can: give `finder` a function that asks it, and `banks` the names it knows. Nothing else changes.
    finder: mock?.find,
    banks: mock == null ? const ['Demo Bank'] : demoBanks,
    lookPause: const Duration(milliseconds: 300),
    stepPause: const Duration(milliseconds: 350),
  );
  flow.onBug = (e, s) => FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'bank_core'));
  await flow.start();
  runApp(BankApp(flow: flow, mock: mock));
}

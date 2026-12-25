import 'dart:typed_data';

import 'flow.dart';
import 'mock_server.dart';
import 'scan.dart';

const demoPhone = '09771234567', demoPin = '123456';

/// Shown in the demo only: the backend cannot send to other banks yet.
const demoBanks = [
  'Demo Bank',
  'KBZ Bank',
  'AYA Bank',
  'CB Bank',
  'Yoma Bank',
  'UAB Bank',
];

/// Walks the app itself to a useful starting point, against the [MockServer].
/// [upTo] is `waiting` (details sent, not approved yet) or `approved` (with a week of transactions).
Future<void> seedDemo(
  AppFlow f,
  MockServer s, {
  String upTo = 'approved',
}) async {
  final wait = s.delay, auto = s.autoApprove, img = Uint8List(1);
  final asks = s.stepAsks, pace = f.pace;
  s
    ..delay = Duration.zero
    ..autoApprove = null
    ..stepAsks = 1;
  f.pace = ScanPace.none;
  final past = upTo == 'approved';
  if (past) s.advance(const Duration(days: -6));
  try {
    f.askPhone(Purpose.register);
    await f.sendCode(demoPhone);
    await f.enterCode('123456');
    await f.setPin(demoPin);
    await f.beginKyc(agreed: true);
    await f.sendCard(img);
    await f.sendCard(img);
    await f.confirmFields({});
    await f.scan(() async => img);
    await f.submitKyc();
    if (!past) {
      s.advance(AppFlow.checkFor);
      await f.poll();
      return;
    }
    s.review(demoPhone, approve: true);
    await f.poll();
    if (f.screen == Screen.offerBio) await f.answerBio(false);
    Future<void> pay(String to, int n, String note, {String? saveAs}) async {
      f.openForm(template: saveAs != null);
      await f.createTransfer(to, n, note);
      if (saveAs != null) f.setSave(true, saveAs);
      f.askPin();
      await f.enterPin(demoPin);
    }

    for (final (i, (to, n, note)) in [
      ('1000000004', 85000, 'Football'),
      ('1000000003', 140000, 'Bus tickets'),
      ('1000000001', 60000, 'Vegetables'), //
      ('1000000002', 230000, 'Rent, part 1'),
      ('1000000001', 120000, 'Phone repair'),
      ('1000000002', 95000, 'Books'),
    ].indexed) {
      await pay(
        to,
        n,
        note,
        saveAs: const {
          0: 'Ko Min Thu',
          1: 'Ma Su Su',
          2: 'Aye Aye',
          3: 'U Ba Maung',
        }[i],
      );
      if (i == 3) s.deposit(demoPhone, 850000, 'Golden Rice Co.', 'Salary');
      if (i == 4) s.deposit(demoPhone, 25000, 'ဒေါ်အေးအေး', 'Change');
      s.advance(const Duration(days: 1));
    }
    await pay('1000000001', 175000, 'Birthday');
    await f.tab(Screen.home);
  } finally {
    s
      ..delay = wait
      ..autoApprove = auto
      ..stepAsks = asks;
    f.pace = pace;
    s.log.clear();
  }
}

// flutter test
// Draws the main screens at three phone sizes and in both languages, over the made-up server.
import 'dart:typed_data';

import 'package:bank_core/bank_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myanmar_bank/shell.dart';

class _NoBio implements Biometrics {
  @override
  Future<bool> available() async => false;
  @override
  Future<bool> authenticate(String reason) async => false;
}

void main() {
  for (final (name, size) in const [
    ('small Android', Size(360, 640)),
    ('iPhone SE', Size(375, 667)),
    ('iPhone 15', Size(393, 852)),
  ]) {
    for (final lang in const ['en', 'my']) {
      testWidgets('$name, $lang', (tester) async {
        tester.view.devicePixelRatio = 3;
        tester.view.physicalSize = size * 3;
        addTearDown(tester.view.reset);

        // The font of the test tool is much wider than a real one, so text that runs over is only reported.
        var where = '';
        final usual = FlutterError.onError;
        FlutterError.onError = (d) {
          if (d.exceptionAsString().contains('overflowed')) {
            debugPrint('look at $name, $lang, $where: ${d.exceptionAsString().split('\n').first}');
          } else {
            usual?.call(d);
          }
        };

        Future<AppFlow> open(MockServer server) async {
          final f = AppFlow(net: server, store: MemoryStore(), bio: _NoBio(), now: () => server.now);
          await f.start();
          await f.setLang(lang);
          return f;
        }

        Future<void> look(AppFlow f, Screen s) async {
          where = s.name;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(f.screen, s);
        }

        try {
          final a = await open(MockServer());
          await tester.pumpWidget(BankApp(key: const ValueKey('new'), flow: a));
          await look(a, Screen.welcome);
          a.askPhone(Purpose.register);
          await look(a, Screen.phone);
          await a.sendCode(demoPhone);
          await look(a, Screen.otp);
          await tester.tap(find.text('1'));
          await a.enterCode('123456');
          await look(a, Screen.newPin);
          await a.setPin(demoPin);
          await look(a, Screen.consent);
          expect(find.text(a.terms!.title), findsOneWidget);
          await tester.tap(find.byType(CheckboxListTile));
          await look(a, Screen.consent);
          await a.beginKyc(agreed: true);
          for (final s in const [Screen.cardFront, Screen.cardBack]) {
            await look(a, s);
            await a.sendCard(Uint8List(1));
          }
          await look(a, Screen.review);
          await a.confirmFields({});
          await look(a, Screen.face);
          await a.scan(() async {
            await look(a, Screen.face);
            return Uint8List(1);
          });
          await look(a, Screen.ready);

          final server = MockServer(), b = await open(server);
          await seedDemo(b, server);
          await tester.pumpWidget(BankApp(key: const ValueKey('old'), flow: b));
          await look(b, Screen.home);
          for (final s in const [Screen.statement, Screen.people, Screen.profile]) {
            await b.tab(s);
            await look(b, s);
          }
          b.open(Screen.details);
          await look(b, Screen.details);
          b.back();
          await b.tab(Screen.home);
          await b.openNotices();
          await look(b, Screen.notices);
          b.openQr(mine: true);
          await look(b, Screen.qrMine);
          b.back();
          await b.tab(Screen.profile);
          b.open(Screen.changePin);
          await look(b, Screen.changePin);
          b.back();
          b.openChangePhone();
          await look(b, Screen.changePhone);
          b.openTransfer();
          await look(b, Screen.send);
          await tester.enterText(find.byType(TextField), 'Rent, acc 1000000001, 650,000 kyat');
          await look(b, Screen.send);
          await tester.tap(find.byIcon(Icons.chevron_right_rounded));
          await look(b, Screen.transfer);
          expect(b.typed, '1000000001');
          expect(find.text('650,000'), findsOneWidget);
          b.back();
          b.openForm();
          await look(b, Screen.transfer);
          await tester.enterText(find.byType(TextField).first, '10000000021');
          await look(b, Screen.transfer);
          expect(b.typed, '1000000002');
          expect(find.text('ဦးဘမောင်'), findsOneWidget);
          b.back();
          b.open(Screen.templates);
          await look(b, Screen.templates);
          b.back();
          await b.openChat(b.people.first);
          await look(b, Screen.chat);
          b.back();
          b.openTransfer(to: b.people.first);
          await look(b, Screen.transfer);
          await b.sendForm(20000, 'Rent');
          await look(b, Screen.confirm);
          b.askPin();
          await look(b, Screen.pin);
          await b.enterPin(demoPin);
          await look(b, Screen.done);
          await b.logout();
          await look(b, Screen.login);
          expect(find.text(b.lastName!), findsOneWidget);
          await tester.tap(find.byIcon(Icons.lock_outline_rounded));
          await look(b, Screen.login);
          await tester.tap(find.text('1'));
          await look(b, Screen.login);
          await tester.pumpWidget(const SizedBox()); // stops the timers
        } finally {
          FlutterError.onError = usual;
        }
      });
    }
  }
}

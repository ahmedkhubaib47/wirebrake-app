import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wirebrake/app/providers.dart';
import 'package:wirebrake/core/services/phone_actions.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/core/widgets/common.dart';
import 'package:wirebrake/features/brake/brake_screen.dart';
import 'package:wirebrake/features/help/ask_family_screen.dart';
import 'package:wirebrake/features/help/help_now_screen.dart';
import 'package:wirebrake/features/help/my_bank_screen.dart';
import 'package:wirebrake/features/home/home_screen.dart';
import 'package:wirebrake/features/recovery/first_call.dart';
import 'package:wirebrake/features/recovery/incident_report.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'helpers.dart';

const _device = MethodChannel('com.wirebrake.app/device');

Future<void> _open(WidgetTester t, String row) async {
  await t.tap(find.text('More'));
  await t.pumpAndSettle();
  await scrollTo(t, find.text(row));
  await t.tap(find.text(row));
  await t.pumpAndSettle();
}

/// One screen on its own, with links recorded instead of opened.
Future<List<Uri>> _pumpScreen(
  WidgetTester t,
  Widget screen, {
  List<TrustedContact> contacts = const [],
  List<SavedBank> banks = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  final store = LocalStore(await SharedPreferences.getInstance());
  await store.saveContacts(contacts);
  await store.saveBanks(banks);
  t.view.physicalSize = const Size(1200, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final opened = <Uri>[];
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        vaultProvider.overrideWithValue(MemoryVault()),
        uriOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
      child: MaterialApp(home: screen),
    ),
  );
  await t.pumpAndSettle();
  return opened;
}

const _sara = TrustedContact(
  id: '1',
  name: 'Sara',
  phone: '(404) 555-0123',
  relationship: 'daughter',
);

void main() {
  testWidgets('help now is one tap from home and shows three steps', (t) async {
    await pumpApp(t);
    await t.tap(find.text('Help me now'));
    await t.pumpAndSettle();
    expect(find.text('Hang up, or stop typing'), findsOneWidget);
    expect(find.text('Do not pay. Do not read out a code.'), findsOneWidget);
    expect(find.text('Call someone you know'), findsOneWidget);
    expect(find.textContaining('call 911'), findsOneWidget);
  });

  testWidgets('the home screen button opens help in a running app', (t) async {
    await pumpApp(t);
    Future<void> ask(String route) async {
      await t.binding.defaultBinaryMessenger.handlePlatformMessage(
        _device.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('openRoute', route),
        ),
        (_) {},
      );
      await t.pumpAndSettle();
    }

    await ask('/settings');
    expect(find.byType(HomeScreen), findsOneWidget);
    await ask('/help');
    expect(find.byType(HelpNowScreen), findsOneWidget);
  });

  testWidgets('my bank: a costly number is refused, a real one saved', (
    t,
  ) async {
    await pumpApp(t);
    await _open(t, "My bank's number");
    await t.enterText(find.byType(TextField).at(0), 'First Bank');
    await t.enterText(find.byType(TextField).at(1), '900-555-0123');
    await t.tap(find.byType(Checkbox));
    await t.pump();
    await t.tap(find.text('Save this number'));
    await t.pumpAndSettle();
    expect(find.textContaining('does not look like a bank'), findsOneWidget);
    expect(find.text('Call First Bank'), findsNothing);

    await t.enterText(find.byType(TextField).at(1), '404-555-0123');
    await t.tap(find.text('Save this number'));
    await t.pumpAndSettle();
    expect(find.text('Call First Bank'), findsOneWidget);
    expect(find.text('(404) 555-0123'), findsOneWidget);
  });

  testWidgets('saved bank opens the dialer with its number', (t) async {
    final opened = await _pumpScreen(
      t,
      const Scaffold(body: CallMyBank()),
      banks: const [
        SavedBank(id: '1', name: 'First Bank', phone: '4045550123'),
      ],
    );
    await t.tap(find.text('Call First Bank'));
    await t.pumpAndSettle();
    expect(opened.single.toString(), 'tel:4045550123');
  });

  testWidgets('family text asks for STOP or a call, then waits', (t) async {
    final opened = await _pumpScreen(
      t,
      const AskFamilyScreen(
        args: AskFamilyArgs(
          story: 'a family emergency',
          amount: 2000,
          way: 'with gift cards',
          level: 'danger',
        ),
      ),
      contacts: const [_sara],
    );
    await t.tap(find.text('Text Sara'));
    await t.pumpAndSettle();
    final uri = opened.single;
    expect(uri.scheme, 'sms');
    expect(uri.path, '4045550123');
    final body = uri.queryParameters['body']!;
    expect(body, contains(r'$2000 with gift cards'));
    expect(body, contains('reply STOP or call me'));
    expect(uri.toString(), isNot(contains('+')));

    expect(find.text('Do not pay while you wait'), findsOneWidget);
    await t.tap(find.text('No answer yet'));
    await t.pumpAndSettle();
    expect(find.textContaining('the answer is to wait'), findsOneWidget);
  });

  testWidgets('first-hour help says who to call and what to say', (t) async {
    await pumpApp(t);
    await t.tap(find.text('I already paid'));
    await t.pumpAndSettle();
    await t.tap(find.text('Gift cards'));
    await t.pump();
    await t.tap(find.text('Show my recovery steps'));
    await t.pumpAndSettle();
    expect(find.text('Call the gift card company first'), findsOneWidget);
    expect(find.textContaining('I was tricked into sending'), findsOneWidget);

    // Leaving and coming back keeps the place.
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.tap(find.text('I already paid'));
    await t.pumpAndSettle();
    expect(find.text('Call the gift card company first'), findsOneWidget);
    await t.tap(find.text('Start over'));
    await t.pumpAndSettle();
    expect(find.text('Call the gift card company first'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('every way of paying has a first call and a script', () {
    for (final type in PaymentType.values) {
      expect(firstCall(type).who, endsWith('first'), reason: type.name);
      final script = callScript(type: type, amount: '500');
      expect(script, contains(r'$500'), reason: type.name);
      expect(script, contains('reference number'), reason: type.name);
    }
  });

  test('the text report leaves out empty answers', () {
    final text = incidentReportText(
      const IncidentReportData(
        railLabel: 'Gift cards',
        paidAt: null,
        amount: '500',
      ),
    );
    expect(text, contains(r'Amount: $500'));
    expect(text, isNot(contains('Transaction IDs')));
    expect(text, isNot(contains('When')));
  });

  testWidgets('money tracker adds up payments and keeps them', (t) async {
    final vault = await pumpApp(t);
    await _open(t, 'Money I have sent');
    await t.enterText(find.byType(TextField).first, 'Golden Trade');
    await t.tap(find.text('Start a list'));
    await t.pumpAndSettle();
    for (final amount in ['500', '1500']) {
      await t.enterText(find.byType(TextField).last, amount);
      await t.tap(find.text('Add this payment'));
      await t.pumpAndSettle();
    }
    expect(find.text(r'$2,000 sent'), findsOneWidget);
    expect(find.text('2 payments'), findsOneWidget);
    // "Do they want a fee before you can take money out?" Yes.
    await t.tap(find.widgetWithText(ChoiceChip, 'Yes').at(1));
    await t.pumpAndSettle();
    expect(find.text('What to do after paying'), findsOneWidget);
    expect(await vault.read('money_tracks_v1'), contains('Golden Trade'));
  });

  testWidgets('a slow chat pattern is shown across messages', (t) async {
    await pumpApp(t);
    await _open(t, 'Check a whole conversation');
    await t.enterText(
      find.byType(TextField).first,
      'Hi, is this Jennifer? Sorry, wrong number.\n'
      'Good morning my dear, I feel so close to you.\n'
      'Let us talk on WhatsApp instead.\n'
      'My uncle taught me crypto trading, the profit is great.\n'
      'You must pay a tax fee before you can withdraw.',
    );
    await t.tap(find.text('Check the conversation'));
    await t.pumpAndSettle();
    expect(find.text('How this chat went'), findsOneWidget);
    expect(find.text('Stop and verify'), findsWidgets);
  });

  testWidgets('the teller card leads to a page for staff', (t) async {
    await pumpApp(t);
    await _open(t, 'Show the private help card');
    await t.tap(find.text('For bank or store staff'));
    await t.pumpAndSettle();
    expect(find.text('Ask in private'), findsOneWidget);
    expect(find.textContaining('These are suggestions'), findsOneWidget);
  });

  testWidgets('nothing is chosen for you on the brake', (t) async {
    await pumpApp(t);
    await t.tap(find.text("I'm about to pay"));
    await t.pumpAndSettle();
    final wire = t.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Wire transfer'),
    );
    expect(wire.selected, isFalse);
    expect(find.textContaining('policy'), findsNothing);
  });

  test('a low result never looks like a green light', () {
    expect(riskColor(RiskLevel.low), isNot(WireBrakeColors.safe));
    expect(riskIcon(RiskLevel.low), isNot(Icons.check_circle));
  });

  testWidgets('a number you typed is shown readably', (t) async {
    await pumpApp(t);
    await t.tap(find.text('Check a message'));
    await t.pumpAndSettle();
    await t.tap(find.text('Phone'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '4045550123');
    await scrollTo(t, find.text('Check it now'));
    await t.tap(find.text('Check it now'));
    await t.pumpAndSettle();
    expect(find.text('(404) 555-0123'), findsOneWidget);
  });

  testWidgets('new screens fit a small phone with large text', (t) async {
    await pumpApp(t, viewSize: const Size(360, 720), textScale: 2);
    await scrollTo(t, find.text('Help me now'));
    await t.tap(find.text('Help me now'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: 'help');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
  });

  for (final row in [
    "My bank's number",
    'Money I have sent',
    'Ask my family',
    'Show the private help card',
    'Check a whole conversation',
  ]) {
    testWidgets('$row fits a small phone with large text', (t) async {
      await pumpApp(t, viewSize: const Size(360, 720), textScale: 2);
      await _open(t, row);
      expect(t.takeException(), isNull);
    });
  }
}
